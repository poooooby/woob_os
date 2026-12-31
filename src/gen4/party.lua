-- The party behind the modern menus' Pokemon screen on HeartGold / SoulSilver (src/party.lua's interface, so
-- src/apps/party.lua and party_view.lua are unchanged). Each one's menu is the game's (its field moves, SUMMARY, SWITCH,
-- ITEM or MAIL, another mod's rows through ui.party.submenu); a field move asks the game's own check and starts the
-- game's own way once ours is closed; items, letters and Softboiled go through the game's scripts off the screen
-- (src/gen4/offscreen.lua). A flow talks to the window through `ui` (src/party.lua's header).
--
--   Pt = party(host, Gd, deps)   deps: T, os (offscreen.lua's), bx (Boxes' model), battle (battle.lua's), log ; gmax(mon) ;
--                                own: another game's facts (src/gen5/party.lua): isMail(item), status(mon) -> 0..7,
--                                exp(mon, level) -> this level's, the next one's, its own

local floor, max, min = math.floor, math.max, math.min

local STATUS = { poison = 1, toxic = 1, paralyze = 2, sleep = 3, freeze = 4, burn = 5 }
local STATUS_KEY = { [1] = "sum.status.psn", [2] = "sum.status.par", [3] = "sum.status.slp", [4] = "sum.status.frz",
                     [5] = "sum.status.brn", [7] = "sum.status.fnt" }
local ACT_WORD = { SUMMARY = "party.act.summary", SWITCH = "party.act.switch", ITEM = "party.act.item", MAIL = "party.act.mail",
                   CANCEL = "party.act.cancel", GIVE = "party.act.give", TAKE = "party.act.take", READ = "party.act.read",
                   TAKE_MAIL = "party.act.take", SHIFT = "party.act.shift", ["SEND OUT"] = "party.act.sendOut" }

return function(H, Gd, deps)
  local Pt = {}
  local own = deps.own or {}
  local T, Os, Bx = deps.T, deps.os, deps.bx
  local engine, call = H.engine, Gd.call
  local function log(fmt, ...) if deps.log then pcall(deps.log, fmt, ...) end end
  function Pt.se(name, alt) H.se(name, alt) end
  local function game() return H.game() end

  -- the game's words: \r waits and a new page comes, \f the same after a scroll
  function Pt.pages(text)
    local out = {}
    for page in (tostring(text or "") .. "\r"):gmatch("(.-)[\r\f]") do
      local s = page:gsub("[\n\t\11]", " "):gsub("%c", ""):gsub("%s%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
      if s ~= "" then out[#out + 1] = s end
    end
    if #out == 0 then out[1] = "" end
    return out
  end

  local function isMail(item)
    if own.isMail then return own.isMail(item) end
    local M = engine("src.core.game4.Mail")
    return item ~= nil and M ~= nil and call(M.is, item) == true
  end

  function Pt.card(mon, Tw)
    Tw = Tw or T
    local info = Bx.info(mon, Tw)
    local c = { mon = mon, egg = info.egg, sp = Gd.spOf(mon), name = info.name, level = info.level }
    c.levelText = c.egg and "" or info.levelText
    c.maxHp = max(1, tonumber(info.maxHp) or 1)
    if mon.hp == nil and not c.egg then mon.hp = c.maxHp end
    if not c.egg then
      c.shiny, c.gender = info.shiny == true, info.gender
      c.gmax = deps.gmax and call(deps.gmax, mon) == true or false
      local st = own.status and own.status(mon) or STATUS[mon.status or ""] or 0
      if (tonumber(mon.hp) or 0) <= 0 then st = 7 end
      c.statusId, c.status = st, STATUS_KEY[st] and Tw(STATUS_KEY[st]) or nil
      c.t1, c.t2 = info.types[1] and info.types[1].id, info.types[2] and info.types[2].id
      if c.t2 == c.t1 then c.t2 = nil end
      c.nature, c.ability = info.nature, info.ability
      if c.level < 100 then
        local lo, hi, exp
        if own.exp then lo, hi, exp = own.exp(mon, c.level)
        else
          local full = Gd.full(mon)
          if full and full.growth then
            lo = tonumber(call(full.growth.u32, c.level * 4)) or 0
            hi = tonumber(call(full.growth.u32, (c.level + 1) * 4)) or lo
            exp = tonumber(full.experience) or lo
          end
        end
        if lo and hi > lo then
          c.expK = max(0, min(100, floor((exp - lo) / (hi - lo) * 100)))
          c.expNext = max(0, hi - exp)
          c.expText = Tw.f("party.toNext", c.expNext)
        end
      end
    end
    if info.item then
      c.item, c.itemName, c.itemTitle, c.mail = info.item, info.itemName, info.itemName, isMail(mon.item)
    end
    return c
  end

  -- (under a machine or a stone: whether it's for them, as the game's own menu says)
  function Pt.tag(c, mon)
    local I, g, n = Gd.inventory(), game(), Gd.num(c.item)
    if not (I and g and n) then return nil end
    if I.move(n) then
      local able, why = I.canTeach(g.cart, n, mon)
      return able and "party.able" or why == 64 and "party.learned" or "party.notAble"
    end
    if call(I.growth, g.cart, n) == "stone" then
      local E = engine("src.core.game4.Evolution")
      return not Gd.isEgg(mon) and E and call(E.target, g.cart, g.player, mon, n) and "party.able" or "party.notAble"
    end
    return nil
  end
  function Pt.tutorTag() return nil end
  function Pt.tutorMove() return nil, "" end
  function Pt.tutor(_, _, ui) ui.back("list") end
  function Pt.eligible() return true end
  function Pt.ally() return nil end
  function Pt.multiActions() return {} end
  function Pt.fullText() return "" end
  function Pt.noneText() return "" end
  function Pt.cancelText() return "" end
  function Pt.pump() end
  function Pt.matchup(_, mon)
    if deps.battle then return deps.battle.matchup(mon) end
  end

  -- ------- each one's menu
  local function moves() return engine("src.core.game4.field.MenuMoves") end
  local function row(act) return { act = act, text = T(ACT_WORD[act]) } end
  local function fieldRow(field) return { act = "FIELD", fm = true, field = field, text = Gd.moveName(field.move) } end

  -- (another mod's rows, through the engine's own check of them)
  local ACTION = { SUMMARY = "SUMMARY", SWITCH = "SWITCH", ITEM = "ITEM", MAIL = "MAIL", CANCEL = "CANCEL" }
  local function hooked(c, i, rows)
    local M, g, MM = engine("src.mods.DSMenus"), game(), moves()
    if not (M and M.party and MM) then return rows end
    local asked = {}
    for k, r in ipairs(rows) do asked[k] = { label = r.text, action = ACTION[r.act], move = r.field and r.field.move, ours = r } end
    local out = call(M.party, g, asked, c.party[i], MM.field)
    if type(out) ~= "table" or #out == 0 then return rows end
    local res = {}
    for k, r in ipairs(out) do
      local own = r.native and r.native.ours
      if r.onSelect then res[k] = { act = "HOOK", text = r.label, onSelect = r.onSelect }
      elseif own then res[k] = { act = own.act, fm = own.fm, field = own.field, text = r.label or own.text }
      elseif r.move then
        res[k] = fieldRow(MM.field(r.move))
        res[k].text = r.label or res[k].text
      end
    end
    return #res > 0 and res or rows
  end
  function Pt.actions(c, i)
    local mon, MM = c.party[i], moves()
    local rows = {}
    for _, field in ipairs(MM and call(MM.of, mon) or {}) do rows[#rows + 1] = fieldRow(field) end
    rows[#rows + 1] = row("SUMMARY")
    if c.party[2] then rows[#rows + 1] = row("SWITCH") end
    if not Gd.isEgg(mon) then rows[#rows + 1] = row(isMail(mon.item) and "MAIL" or "ITEM") end
    rows[#rows + 1] = row("CANCEL")
    return hooked(c, i, rows)
  end
  function Pt.battleActions(c, i)
    local rows = {}
    if c.party[2] and not Gd.isEgg(c.party[i]) then rows[1] = row(c.mode == "battle_faint" and "SEND OUT" or "SHIFT") end
    rows[#rows + 1] = row("SUMMARY")
    rows[#rows + 1] = row("CANCEL")
    return rows
  end
  function Pt.itemActions(_, kind)
    if kind == "MAIL" then return { row("READ"), row("TAKE_MAIL"), row("CANCEL") } end
    return { row("GIVE"), row("TAKE"), row("CANCEL") }
  end
  function Pt.hookRow(c, i, r) if r and r.onSelect then r.onSelect(c.party[i], game()) end end

  function Pt.swap(c, a, b)
    local party = c.party
    if party[a] and party[b] then party[a], party[b] = party[b], party[a] end
  end

  -- ------- the field moves: the game's refusal said here, else ours closed and the game's own way
  function Pt.fieldMove(c, i, _, ui, r)
    local MM, g, field = moves(), game(), r and r.field
    if not (MM and field and c.party[i]) then return ui.back("list") end
    if field.heals then
      if Os.tired(i) then return ui.say(Os.about(127, i), function() ui.back("list") end) end
      return ui.back("softboiled", i)
    end
    local no = MM.refusal(g, field)
    if no then return ui.say(Os.about(no, i), function() ui.back("list") end) end
    ui.leave(function()
      local menu = g.menu
      if not field.stays then g.menu = nil end
      MM.use(g, field, i, menu)
    end)
  end
  function Pt.softboiled(c, from, to, ui)
    if Gd.isEgg(c.party[to]) then return H.se("ui.deny") end
    local got, why = Os.share(from, to)
    if not got then return ui.say(why or Os.about(120, to), function() ui.back("softboiled", from) end) end
    ui.hp(from, got.a0, got.a1, function()
      ui.hp(to, got.b0, got.b1, function()
        ui.say(got.text, function()
          ui.refresh()
          ui.back("list")
        end)
      end)
    end)
  end

  -- ------- items and letters
  function Pt.use(_, i, ui) Os.target(i, ui, function() ui.close() end) end
  function Pt.give(_, i, item, _, ui, after) Os.give(i, item, ui, after) end
  function Pt.take(_, i, ui) Os.take(i, ui) end
  function Pt.takeMail(_, i, ui) Os.mail(i, ui) end
  function Pt.readMail(c, i, ui)
    local L, M, g = engine("src.core.game4.mail.Letter"), engine("src.core.game4.Mail"), game()
    local letter = M and call(M.held, g.cart, c.party[i])
    ui.back("list")
    if L and letter then L.read(g, letter) else log("no letter to read") end
  end
  function Pt.openBag() return false end

  return Pt
end
