-- The Phone's model on HeartGold / SoulSilver: the Pokegear's phone book, with src/phone.lua's interface so the window is
-- the same. A call is the game's own (the engine's Calls: who says what from the cart's tables, side effects and all --
-- a rematch promised, Mom's savings, Oak's rating), read here in place of the Pokegear's card. The favourites and the
-- recent calls are WoobOS's, in the save ("phone").
--
--   Ph = phone(host, Gd, deps)   deps: save (mod.save) ; now() ; place(mapId) -> its name ; jingle(id)
--   Ph.call(s, c) -> text, ok, live   live only when more comes after an answer or a jingle:
--     live = { typed = true (the window types it), text, done, choice = { labels, index } | nil,
--              press() (goes on, with the choice's index), back() (the answer that declines), move(d), step() -> changed }

local KEEP = 30
-- (what a call can ask: the answers' first message in bank 271, how many)
local MENUS = { savings = { 8, 2 }, dex = { 10, 2 }, bothDex = { 12, 3 }, nationalDex = { 15, 2 }, yesNo = { 18, 2 } }

return function(H, Gd, deps)
  deps = deps or {}
  local engine, call = H.engine, Gd.call
  local Ph = { KEEP = KEEP, store = deps.save, now = deps.now or os.time }
  local loose = nil
  function Ph.family() return "gen4" end
  function Ph.available(s) return s ~= nil and s.gear == true end

  local function data()
    local store = Ph.store
    local d = store and store:get("phone") or loose
    if type(d) ~= "table" then
      d = { recents = {}, fav = {} }
      if store then store:set("phone", d) else loose = d end
    end
    d.recents, d.fav = d.recents or {}, d.fav or {}
    return d
  end
  local function saved(d) if Ph.store then Ph.store:set("phone", d) end end
  local function log(name, key, text)
    local d = data()
    table.insert(d.recents, 1, { name = tostring(name or "?"), key = key, text = tostring(text or ""), at = Ph.now(),
                                 incoming = false })
    while #d.recents > KEEP do d.recents[#d.recents] = nil end
    saved(d)
    return d.recents[1]
  end
  function Ph.recents() return data().recents end
  function Ph.isFav(_, key) return data().fav[key] == true end
  function Ph.toggleFav(_, key)
    local d = data()
    d.fav[key] = not d.fav[key] or nil
    saved(d)
    return d.fav[key] == true
  end
  function Ph.picture() return nil end
  function Ph.incoming() end

  -- ------- the contacts, in the order the Pokegear's own list has them
  function Ph.contacts(s)
    local Calls, cart, out = engine("src.core.game4.Calls"), Gd.cart(), {}
    if not (Calls and cart and s and type(s.contacts) == "table") then return out end
    local known = {}
    local function add(id)
      id = tonumber(id)
      if not id or known[id] or not s.contacts[tostring(id)] then return end
      known[id] = true
      local e = call(Calls.entry, cart, id)
      if not e then return end
      -- (a trainer's class, or for the others who they are)
      local role = e.class < 200 and Gd.text(730, e.class) or e.class > 200 and Gd.text(271, e.class - 201 + 38) or ""
      out[#out + 1] = { key = "h" .. id, id = id, name = Gd.title(Gd.text(e.bank, 0) or "?"), desc = Gd.title(role or ""),
                        pic = -1, place = deps.place and deps.place(tostring(e.map)) or "", nearby = e.map == s.map,
                        rematch = call(Calls.seeking, s, id) == true, canCall = true, check = {} }
    end
    for _, id in ipairs(type(s.phoneOrder) == "table" and s.phoneOrder or {}) do add(id) end
    for id = 0, (call(Calls.count, cart) or 0) - 1 do add(id) end
    return out
  end

  -- ------- a call
  -- (the phone's two lines: a break inside a page is a space, a page a bubble of its own)
  local function pagesOf(raw)
    local out = {}
    for page in tostring(raw):gmatch("[^\r]+") do
      page = page:gsub("%-\n", "-"):gsub("[\n\f\v]", " "):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
      if page ~= "" then out[#out + 1] = page end
    end
    return table.concat(out, "\n\n")
  end

  function Ph.call(s, c)
    local Calls, Maps, Dialogue = engine("src.core.game4.Calls"), engine("src.core.game4.Maps"), engine("src.core.game4.Dialogue")
    local cart = Gd.cart()
    if not (Calls and Maps and Dialogue and cart and c and c.id) then return nil, false end
    -- (somewhere the Pokegear has no signal: its own words for that)
    local here = Maps.all[s.map]
    if here and not here.callOut then return pagesOf(Gd.text(271, 37) or "..."), true end
    -- (a ringing phone stops when the player calls somebody)
    local Phone, g = engine("src.core.game4.field.Phone"), H.game()
    if Phone and g then pcall(Phone.stop, g) end
    local talk = call(Calls.new, cart, s, { contact = c.id }, call(Dialogue.new, cart))
    if not talk then return nil, false end

    local live = { typed = true, text = "", done = false, choice = nil }
    local waiting, changed, entry = nil, false, nil
    local function follow(answer)
      local said = {}
      local function add(e)
        said[#said + 1] = pagesOf(e.text)
        if e.sound and deps.jingle then pcall(deps.jingle, e.sound) end
      end
      if waiting then add(waiting) waiting = nil end
      live.choice = nil
      while true do
        local ok, e = pcall(talk.next, talk, answer)
        answer = nil
        if not ok then
          if H.log then H.log("the call broke off: %s", tostring(e)) end
          live.done = true
          break
        end
        if not e then live.done = true break end
        if e.menu then
          local m, labels = MENUS[e.menu], {}
          for i = 1, m and m[2] or 0 do labels[i] = Gd.text(271, m[1] + i - 1) or "?" end
          live.choice = { labels = labels, index = 1 }
          break
        end
        -- (a jingle goes with its own words: they wait for the ones before them to be read)
        if e.sound and #said > 0 then waiting = e break end
        add(e)
      end
      if #said > 0 then live.text = (live.text ~= "" and live.text .. "\n\n" or "") .. table.concat(said, "\n\n") end
      changed = true
      if entry then
        entry.text = live.text
        saved(data())
      end
    end
    function live.press()
      if not live.done then follow(live.choice and live.choice.index or nil) end
    end
    function live.back()
      if live.choice then
        live.choice.index = #live.choice.labels
        live.press()
      end
    end
    function live.move(d)
      local ch = live.choice
      if ch then ch.index = (ch.index - 1 + d) % #ch.labels + 1 end
    end
    function live.step()
      local was = changed
      changed = false
      return was
    end
    follow()
    changed = false
    if live.text == "" then return nil, false end
    entry = log(c.name, c.key, live.text)
    return live.text, true, not live.done and live or nil
  end
  return Ph
end
