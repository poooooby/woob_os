-- A battle's own Bag and Pokemon screens on HeartGold / SoulSilver, behind our windows: the game's panel (battle/Panels.lua,
-- PanelInput.lua) stays where it is and is never seen, its pages pressed as its buttons would be. So who may come in, what
-- an item does, whose turn it costs, and every word are the game's; ours reads what the panel has to say (a refusal, HP
-- being given back, a move to pick) and shows that.
--
--   Bt = battle(host, Gd, deps)   deps: T, os (offscreen.lua's: the words), log
--   Bt.panel() -> the panel a window of ours may stand for | nil, kind ("bag" | "party" | "faint" | "learn")
--   Bt.menu(panel, kind) -> ctx.menu (src/apps/menus.lua) ; Bt.done(m) once that window has closed
--   Bt.left(panel) -> the game's own after all ; Bt.current() -> the battle our window is over | nil
--   for the Bag and party rules: Bt.pockets(), Bt.fits(n), Bt.use(id, ui), Bt.party(), Bt.target(i, ui), Bt.chance(id),
--   Bt.matchup(record)

return function(H, Gd, deps)
  local Bt = {}
  local T, Os = deps.T, deps.os
  local engine, call = H.engine, Gd.call
  local cur = nil
  local gone = setmetatable({}, { __mode = "k" })
  local function log(fmt, ...) if deps.log then pcall(deps.log, fmt, ...) end end
  local function Medicine() return engine("src.core.game4.battle.Medicine") end

  function Bt.left(panel) gone[panel] = true end
  function Bt.current() return cur and cur.battle or nil end

  local KIND = { bag = "bag", party = "party", learn = "learn" }
  function Bt.panel()
    local g = H.game()
    local b = g and g.battle
    local p = b and b.panel
    if type(p) ~= "table" or gone[p] or g.pc or g.namingScreen then return nil end
    -- (a lesson plays itself; a link battle waits for nobody; a partner's Pokemon stand among the Frontier's)
    if b.phase ~= "choose" or b.tutorialMode or b.duel or b.partner and b.frontier or b.anim or b.transition then return nil end
    local kind = KIND[p.page]
    if not kind then return nil end
    return p, p.forced and "faint" or kind
  end

  -- what the panel says, in the bank of the screen it says it on
  local BAG = { bag = true, pocket = true, item = true }
  local function words(p)
    local named = p.named or p.mon or {}
    local text = Os.text(p.bank or (BAG[p.page] and 5 or 6), p.notice, named.name)
    return text ~= "" and text or T("party.notAble")
  end

  function Bt.menu(p, kind)
    local b = H.game().battle
    cur = { battle = b, panel = p, kind = kind }
    if kind == "bag" then return { kind = "bag", battle = true } end
    if kind == "learn" then
      return { kind = "summary", list = { p.player }, index = 1, learn = p.newMove and p.newMove.id,
               back = "party.title" }
    end
    return { kind = "party", party = p.records, order = p.order, battle = true, double = b.double == true,
             mode = kind == "faint" and "battle_faint" or "battle_switch", cursor = p.selected,
             validate = function(i) return Bt.send(i) end }
  end

  -- one sent in: nil, or why it can't
  function Bt.send(i)
    local c = cur
    if not c or c.battle.panel ~= c.panel then return nil end
    local p, b = c.panel, c.battle
    p.selected, p.mon = i, p.mons[i]
    local index = p.order[i]
    if index and b:switch(index, p.forced) then return nil end
    p:_refuse(i)
    local why = words(p)
    p:_dismiss()
    return why
  end

  function Bt.done(m)
    local c = cur
    cur = nil
    if not c or c.battle.panel ~= c.panel then return end
    local p = c.panel
    if c.kind == "learn" then
      local at = m.result and m.result.picked
      return p.onClose(type(at) == "number" and at + 1 or nil)
    end
    -- (put away with nothing done; one who must be chosen is asked for by the game's own)
    if p.forced or not p.onClose then return Bt.left(p) end
    p.onClose()
  end

  -- ------- the Bag
  function Bt.fits(n)
    local M, g = Medicine(), H.game()
    for list = 1, 4 do if M and call(M.listed, g.cart, n, list) then return list end end
    return nil
  end
  local function press(p, cursor)
    p.cursor = cursor
    p:_select()
  end
  -- (what came of it, a step at a time; ui: the Bag page's or the party's)
  local function settle(ui, i, id)
    local c = cur
    if not c then return ui.back("list") end
    local p, b = c.panel, c.battle
    if b.panel ~= p then return ui.battle(id) end
    if p.rise then
      local rise = p.rise
      return ui.hp(i or p.selected, rise.mon.hp, rise.hp, function()
        for _ = 1, 2000 do
          if not p.rise then break end
          p:update(1 / 30)
        end
        ui.refresh()
        c.used = true
        settle(ui, i, id)
      end)
    end
    if p.notice then
      local text = words(p)
      return ui.say(text, function()
        local used = c.used
        c.used = nil
        p:_dismiss()
        -- (used: the turn went on, and the panel may have made way for the next one's)
        if used then
          if b.panel == p then b.panel = nil end
          return ui.battle(id)
        end
        settle(ui, i, id)
      end)
    end
    if p.page == "restore" then
      local names = {}
      for k, mv in ipairs(p.mon.moves) do names[k] = Gd.moveName(mv.id) end
      return ui.pick(Gd.clean(Os.text(6, 94, p.mon.name)), names, function(k)
        if not k then
          p:_go("party", p.selected)
          return ui.back("list")
        end
        press(p, k + 1)
        settle(ui, i, id)
      end)
    end
    if p.page == "party" and not i then return ui.party("battleUse", id) end
    if i and BAG[p.page] then return ui.close() end
    ui.back("list")
  end
  function Bt.use(id, ui)
    local c, n = cur, Gd.num(id)
    local list = c and n and Bt.fits(n)
    if not list or c.battle.panel ~= c.panel then return ui.back() end
    local p = c.panel
    p:_openPocket(list)
    p.item = n
    p:_go("item")
    press(p, 1)
    settle(ui, nil, id)
  end
  function Bt.party()
    local p = cur and cur.panel
    if not p then return {}, nil, false end
    return p.records, p.order, cur.battle.double == true
  end
  function Bt.target(i, ui, id)
    local c = cur
    local p = c and c.panel
    if not p or c.battle.panel ~= p or p.page ~= "party" then return ui.close() end
    press(p, i)
    settle(ui, i, id)
  end

  -- a Ball's chance, 0 .. 100: a wild one's, unless another mod decides it
  function Bt.chance(id)
    local b, n = Bt.current(), Gd.num(id)
    if not b or b.trainer or not n or Bt.fits(n) ~= 2 then return nil end
    local R, C = engine("src.mods.Runtime"), engine("src.core.game4.battle.Capture")
    if R and R.wantsHook and call(R.wantsHook, "catch.rate") then return nil end
    return C and tonumber(call(C.chance, b, n)) or nil
  end

  -- how one fares against those across: its moves on them at best, their types on it at worst
  function Bt.matchup(record)
    local c, Types = cur, engine("src.core.game4.battle.Types")
    local p, b = c and c.panel, c and c.battle
    local mon
    for i, r in pairs(p and p.records or {}) do if r == record then mon = p.mons[i] end end
    if not (mon and Types) or mon.egg then return nil end
    local function on(kind, who)
      local k = kind and tonumber(call(Types.matchup, kind, who.primary)) or 1
      if who.secondary and who.secondary ~= who.primary then k = k * (tonumber(call(Types.matchup, kind, who.secondary)) or 1) end
      return k
    end
    local atk, def
    for _, foe in ipairs(b.double and b.foes or { b.foe }) do
      if foe.hp > 0 then
        def = math.max(def or 0, on(foe.primary, mon))
        if foe.secondary and foe.secondary ~= foe.primary then def = math.max(def, on(foe.secondary, mon)) end
        for _, mv in ipairs(mon.moves or {}) do
          if (tonumber(mv.power) or 0) > 0 then atk = math.max(atk or 0, on(mv.type, foe)) end
        end
      end
    end
    if not def then return nil end
    return atk, def
  end

  return Bt
end
