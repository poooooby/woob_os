-- Makes src/dialogue_who.lua: whose name stands before the words of each of a cart's messages, by the message's own
-- address, so the dialogue boxes (src/dialogue.lua) know who's talking whatever the words are translated to.
--
--   (from the gen1recomp root, each cart imported) luajit mods/woob_os/tools/build_speakers.lua <game> > <game>.txt
--   luajit mods/woob_os/tools/build_speakers.lua join <dir>     every <game>.txt there -> src/dialogue_who.lua
--
-- Only addresses and our own looks' keys are written, none of the words. A look's key: somebody with a look of their own;
-- "name": anybody else named; "none": a word and a colon that's nobody ("IN BAG: ").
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
for key, ir in pairs(dofile(GAME .. "/data/generated/gba/scripts/text.lua")) do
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
    for _, L in ipairs(pages) do
      L.n = #L
      local name = Dg._.spoken(L)
      if name then
        local v = NOBODY[name] and "none" or ALSO[name] or names[name] or "name"
        by[v] = by[v] or {}
        table.insert(by[v], at)
        break
      end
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
  print(("    %s = \"%s\","):format(k, table.concat(by[k], " ")))
end
print("  },")
print("--END")
