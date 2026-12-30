-- Makes src/dialogue_who.lua: whose name stands before the words of each of a cart's messages, by the message's own
-- address, so the dialogue boxes (src/dialogue.lua) know who's talking whatever the words are translated to.
--
--   (from the gen1recomp root, each cart imported) luajit mods/woob_os/tools/build_speakers.lua <game> > <game>.txt
--   luajit mods/woob_os/tools/build_speakers.lua join <dir>     every <game>.txt there -> src/dialogue_who.lua
--
-- Only addresses and our own looks' keys are written, none of the words. A look's key: somebody with a look of their own;
-- "name": anybody else named; "none": a word and a colon that's nobody ("IN BAG: "); "on": no name, said by whoever was
-- named last in the same script (the cart names a person once, not again after "RED received the POKéDEX."); "a+b": two
-- people, a page each.
local GAMES = { "firered", "leafgreen", "ruby", "sapphire", "emerald" }
if arg[1] == "join" then
  local out = assert(io.open("mods/woob_os/src/dialogue_who.lua", "wb"))
  out:write("-- Made by tools/build_speakers.lua: who's named before each of a cart's messages, by the message's address (g3:08......).\n",
            "return {\n")
  for _, g in ipairs(GAMES) do
    local f = assert(io.open(arg[2] .. "/" .. g .. ".txt"))
    out:write(f:read("*a"):match("%-%-BEGIN\n(.-)%-%-END"))
    f:close()
  end
  out:write("}\n")
  out:close()
  return
end
local GAME = assert(arg[1])
-- (the test's own way of loading the mod, up to its first check)
local f = assert(io.open("mods/woob_os/tests/dialogue_test.lua"))
local src = f:read("*a"):gsub("\r\n", "\n")
f:close()
src = src:sub(1, src:find("-- the game's own drawing, counted", 1, true) - 1) .. "\nreturn Dg"
local Dg = assert(loadstring(src))(GAME)
local NOBODY = {}
for w in ("BATTLES|IN BAG|NAME|NUMERICAL MODE|PLAYER|POKéDEX|POWDER QTY|RIBBONS|ROOFTOP|ROOFTOP SQUARE|SWAP|TENSION|WINNING TRAINERS|YOUR PC STATUS"):gmatch("[^|]+") do NOBODY[w] = true end
-- (people the trainers' list has under another name)
local rse = GAME ~= "firered" and GAME ~= "leafgreen"
local ALSO = rse and { DAD = "g_normal", TATE = "g_psychic", LIZA = "g_psychic" } or { RV = "rival", GRUNT = "name" }
local names, by = Dg._.nameKeys(), {}
local TEXT = dofile(GAME .. "/data/generated/gba/scripts/text.lua")
local whoSays = {}
for key, ir in pairs(TEXT) do
  local at = key:match("^g3:08(%x%x%x%x%x%x)$")
  if at then
    local pg = {}
    local pages = { pg }
    for _, seg in ipairs(ir) do
      if seg.t == "text" then
        for ch in seg.s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do pg[#pg + 1] = { s = ch } end
      elseif seg.t == "nl" or seg.t == "scroll" then pg[#pg + 1] = { s = "\n", nl = true }
      elseif seg.t == "para" then
        pg = {}
        pages[#pages + 1] = pg
      elseif seg.t == "rival" then pg[#pg + 1] = { s = "R" } pg[#pg + 1] = { s = "V" }
      elseif seg.t == "player" or seg.t == "strvar" or seg.t == "dynamic" then pg[#pg + 1] = { s = "9" } end
    end
    local first, both = nil, nil
    for _, L in ipairs(pages) do
      L.n = #L
      local name = Dg._.spoken(L)
      if name then
        local v = NOBODY[name] and "none" or ALSO[name] or names[name] or "name"
        if not first then first = v
        elseif v ~= first and v ~= "name" and v ~= "none" and first ~= "none" then both = first .. "+" .. v break end
      end
    end
    if first then
      local v = both or first
      by[v] = by[v] or {}
      table.insert(by[v], at)
      whoSays[at] = v
    end
  end
end
-- ------- the messages with no name that come after a named one in a script, however it gets there
local function plain(ir)
  local o = {}
  for _, s in ipairs(ir or {}) do o[#o + 1] = s.t == "text" and s.s or "<" .. s.t .. ">" end
  return table.concat(o)
end
local SCRIPTS
do
  local h = assert(io.open(GAME .. "/data/generated/gba/scripts/scripts.lua", "rb"))
  SCRIPTS = assert(loadstring(h:read("*a")))()
  h:close()
end
local after, been = {}, {}
local ITEM = { [0] = true, [1] = true, [7] = true, [8] = true, [9] = true }
local function walk(key, named, depth)
  local rows = SCRIPTS[key]
  if not rows or depth > 40 then return named end
  local tag = key .. "|" .. tostring(named)
  if been[tag] ~= nil then return been[tag] end
  been[tag] = named
  local buf, fan = nil, false
  local function say(m, sys)
    if not (type(m) == "string" and TEXT[m]) then return end
    local v = whoSays[m:match("^g3:08(%x+)$")]
    if v and v ~= "none" then named = true
    elseif named and not v and not sys then after[m] = true end
  end
  for i = 1, #rows do
    local r = rows[i]
    local op, to = r.op, nil
    for q = 1, 4 do
      local x = r[q]
      if type(x) == "number" and x > 0x8000000 then x = ("g3:%08x"):format(x) end
      if type(x) == "string" and SCRIPTS[x] then to = x end
    end
    if op == "playfanfare" then fan = true
    elseif op == "loadword" and type(r[2]) == "string" then buf = r[2]
    elseif op == "callstd" then
      say(buf, ITEM[r[1]])
      buf, fan = nil, false
    elseif op == "message" then
      local sys = fan
      for j = i + 1, i + 3 do sys = sys or rows[j] and rows[j].op == "waitfanfare" end
      say(r[1] == 0 and buf or r[1], sys)
      fan = false
    elseif to and (op:find("^goto") or op:find("^call")) then
      local out = walk(to, named, depth + 1)
      if op == "goto" then named = out break end
      if op:find("^call") then named = named or out end
    elseif op == "end" or op == "return" then break end
  end
  been[tag] = named
  return named
end
for key in pairs(SCRIPTS) do walk(key, false, 0) end
-- read through by hand, by address: what nobody says ("RED received ...", a full BOX) and what somebody else does with no
-- name of theirs; with a look, whose sort they are. The other version's are the same words at another address.
local OF = { firered = "firered", leafgreen = "firered", ruby = "ruby", sapphire = "ruby", emerald = "emerald" }
local SKIP = {
  firered = "173676 17f888 18dd52 18e4af 18e5ea 18f062 18f0e8 1a11ec 1a56a7 1a5cf1 1a5d31 1a5d6e 1a5db1",
  ruby = "169ea2 169f5c 1719f4 1793bb 1793fd 17a7fd 18048b 181352 18136a 181428 181459 1a0ce2 1a0d0f 1a6db6 1a6dcc 1b4a70 1b5ffc",
  emerald = "1df1a6 1e1adb 1e1e11 1edc8f 1edfa0 1f0c0c 1f5b43 1f7e89 1f826f 203b9d 203bdf 206162 206377 2063ca 20d94a 20f18d 20f1a5 "
    .. "20f263 20f294 221aea 22df6a 23290e 235279 2423cd 242481 24c9be 24c9e1 24ca04 24ca44 24ca86 24cb34 24cb9d 24d0f6 24d127 "
    .. "24d677 24d6be 25036d 250629 257ce9 257d17 257d50 257d88 257dc1 257df9 257e31 257e6b 257e9e 257edb 257f04 257f45 257fbb 25810d "
    .. "2582f9 272ad0 272b1a 273216 273256 273296 2732d9 27331c 273374 27bc00 27bc16 2b603a",
}
local ELSE = {
  firered = { rocket = "17b0b9 17b20b 17b2ef 17b399", name = "1a450b 1a4566 1a458e 1a45e8" },
  ruby = { rival = "179f27", team = "1656dc 17ee21 17ee86 17eec5 17ef0a 17ef82 17f19e" },
  emerald = { rival = "2058b1", aqua = "1de724 20be93 20befa 20bf35 20bf7a 20bff2 20c059 22c268" },
}
do
  local from = OF[GAME]
  local base = from == GAME and TEXT or dofile(from .. "/data/generated/gba/scripts/text.lua")
  local fixed = {}
  local function mark(list, v)
    for a in list:gmatch("%x+") do
      local s = plain(assert(base["g3:08" .. a], a))
      fixed[s] = v
    end
  end
  mark(SKIP[from], false)
  for look, list in pairs(ELSE[from]) do mark(list, look == "team" and (GAME == "ruby" and "magma" or "aqua") or look) end
  for m in pairs(after) do
    local at = m:match("^g3:08(%x+)$")
    local v = fixed[plain(TEXT[m])]
    if v == nil then v = "on" end
    if at and v then
      by[v] = by[v] or {}
      table.insert(by[v], at)
    end
  end
end
print("--BEGIN")
print(("  %s = {"):format(GAME))
local keys = {}
for k in pairs(by) do keys[#keys + 1] = k end
table.sort(keys)
for _, k in ipairs(keys) do
  table.sort(by[k])
  print(("    %s = \"%s\","):format(k:find("+", 1, true) and '["' .. k .. '"]' or k, table.concat(by[k], " ")))
end
print("  },")
print("--END")
