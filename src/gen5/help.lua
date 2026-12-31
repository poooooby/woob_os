-- The Help app's model on Black / White: the PC's own Help System (src/core/game5/menu/Help.lua), its topics, its words
-- and its pictures out of the cart, and which were read, kept where the game keeps it. The cart's lines are broken for
-- its small screen: here they're whole paragraphs, points and headings.
--
--   Hp = help(host, Gd, deps)   deps.pixels(host) -> src/gen5/pixels.lua's ; deps.log
--   Hp.groups(s) -> { { index, title, topics = { topic } } }   the ones open to the player (kept until that changes)
--   topic = { title, mark, pages = { { blocks = { { kind = "p" | "point" | "head", text } }, picture (or nil) } } }
--   Hp.isRead(s, topic) ; Hp.read(s, topic) ; Hp.unread(s, group) -> how many
--   Hp.picture(id) -> an image of 256 x 192, or nil (the last few kept) ; Hp.forget()

local TOPICS, PICTURES, BANK = "a/2/2/3", "a/2/3/1", 62
local PLAIN = 72      -- (the picture of a page that has none: a plain screen)
local KEEP = 3
local SAID = { PC = true, ID = true, IR = true, TM = true, HM = true, MCHN = true }

return function(H, Gd, deps)
  deps = deps or {}
  local Hp = {}
  local engine = H.engine
  local told = false
  local function warn(why)
    if deps.log and not told then
      told = true
      deps.log("the Help System can't be read: %s", tostring(why))
    end
  end

  local function line(id)
    local g = H.game()
    local got = Gd.call(g.text.get, g.text, BANK, id)
    return type(got) == "string" and (got:gsub("{%x+:[%d,]*}", ""):gsub('"', "”")) or ""
  end
  local function title(id)
    -- (word by word: one with small letters already -- "Wi-Fi" -- stays, and so do the letters that are said)
    return (line(id):gsub("%S+", function(w)
      if w:find("%l") or SAID[w] or not deps.titled then return w end
      if w:sub(1, #"“") == "“" then return "“" .. deps.titled(w:sub(#"“" + 1)) end
      return deps.titled(w)
    end))
  end

  -- the cart's lines -> paragraphs: an empty line ends one, "-" and "*" begin a point, "■" a heading ; a line that
  -- stops well short of the screen's side, or on a colon, was meant to end there
  local SHORT = 24
  local function blocks(text)
    local out, now, last = {}, nil, ""
    for raw in (text .. "\n"):gmatch("(.-)\n") do
      local l = raw:gsub("%s+$", "")
      local point = l:match("^%s*[%-%*]%s*(.+)$")
      local head = l:match("^■%s*(.+)$")
      if l == "" then now = nil
      elseif head then out[#out + 1], now = { kind = "head", text = head }, nil
      elseif point then
        now = { kind = "point", text = point }
        out[#out + 1] = now
      elseif now and not (now.kind == "point" and #last < SHORT and not raw:find("^%s")) and not last:find(":$") then
        now.text = now.text .. " " .. l:gsub("^%s+", "")
      else
        now = { kind = "p", text = (l:gsub("^%s+", "")) }
        out[#out + 1] = now
      end
      last = l
    end
    return out
  end
  Hp.blocks = blocks

  local all
  local function contents()
    if all ~= nil then return all or nil end
    local ok, made = pcall(function()
      local Binary = engine("src.import.gen5.Binary")
      local cart = H.game().cart
      local function rows(data, offsets)
        local index, d = Binary.reader(cart:member(TOPICS, offsets)), Binary.reader(cart:member(TOPICS, data))
        local at = {}
        for i = 0, index.u16(0) - 1 do at[i + 1] = index.u16(2 + 2 * i) end
        return at, d.u16
      end
      local topics, groups = {}, {}
      local at, u16 = rows(11, 12)
      for i, first in ipairs(at) do
        local t = { titleId = u16(first + 6), needs = u16(first + 8), mark = u16(first + 10), raw = {} }
        for p = 1, u16(first + 12) do t.raw[p] = { text = u16(first + 10 + 4 * p), picture = u16(first + 12 + 4 * p) } end
        t.title = title(t.titleId)
        topics[i] = t
      end
      at, u16 = rows(9, 10)
      for i, first in ipairs(at) do
        local g = { index = i, title = title(u16(first + 2)), topics = {} }
        for k = 1, u16(first + 4) do g.topics[k] = topics[u16(first + 4 + 2 * k) + 1] end
        groups[i] = g
      end
      return groups
    end)
    if not ok then warn(made) end
    all = ok and made or false
    return all or nil
  end

  -- (the game's own conditions: once there's the National Pokedex, once the Poke Transfer Lab is open)
  local function open(s, t)
    if t.needs == 1 then return s.nationalDex == true end
    if t.needs == 2 then return (s.flags or {})[0x960] == true end
    return t.needs == 0
  end
  local kept = {}
  function Hp.groups(s)
    local groups = s and contents()
    if not groups then return {} end
    local key = (s.nationalDex == true and 1 or 0) + ((s.flags or {})[0x960] == true and 2 or 0)
    if kept[key] then return kept[key] end
    local out = {}
    for _, g in ipairs(groups) do
      local list = {}
      for _, t in ipairs(g.topics) do
        if open(s, t) then
          if not t.pages then
            t.pages = {}
            for p, page in ipairs(t.raw) do t.pages[p] = { blocks = blocks(line(page.text)), picture = page.picture ~= PLAIN and page.picture or nil } end
          end
          list[#list + 1] = t
        end
      end
      if #list > 0 then out[#out + 1] = { index = g.index, title = g.title, topics = list } end
    end
    kept[key] = out
    return out
  end

  function Hp.isRead(s, topic)
    local marks = s and s.help
    for i = 1, marks and #marks or 0 do if marks[i] == topic.mark then return true end end
    return false
  end
  function Hp.read(s, topic)
    if not s or Hp.isRead(s, topic) then return end
    s.help = s.help or {}
    table.insert(s.help, topic.mark)
  end
  function Hp.unread(s, group)
    local n = 0
    for i = 1, #group.topics do if not Hp.isRead(s, group.topics[i]) then n = n + 1 end end
    return n
  end

  local shots, order = {}, {}
  function Hp.picture(id)
    if shots[id] ~= nil then return shots[id] or nil end
    local Px = deps.pixels
    local ok, img = pcall(Px and Px.picture or error, H.game().cart, PICTURES, id, 256, 192)
    if not ok then warn(img) end
    shots[id] = ok and img or false
    order[#order + 1] = id
    while #order > KEEP do
      local old = table.remove(order, 1)
      if shots[old] and shots[old].release then shots[old]:release() end
      shots[old] = nil
    end
    return shots[id] or nil
  end
  function Hp.forget()
    for id, img in pairs(shots) do
      if img and img.release then img:release() end
      shots[id] = nil
    end
    for i = #order, 1, -1 do order[i] = nil end
  end
  return Hp
end
