-- Every headless test on every cart it covers, one after another, a line each; exits 1 when any failed.
-- From the gen1recomp root (the carts imported):
--   luajit mods/woob_os/tests/run_all.lua [name ...]     -- e.g. desktop gb: only those files
-- Each runs in its own luajit (a test loads the mod and the engine into its process); the full log of one that
-- failed is printed after the summary.

local T = "mods/woob_os/tests/"
local GEN3 = { "firered", "leafgreen", "ruby", "sapphire", "emerald" }
local GB = { "red", "blue", "yellow", "gold", "silver", "crystal" }
local RUNS = {
  { "desktop", GEN3 }, { "pad", GEN3 }, { "map3d", GEN3 }, { "pokenav", GEN3 }, { "world", GEN3 },
  { "world3d", GEN3 }, { "menus", GEN3 }, { "pokecenter", GEN3 }, { "gb", GB },
  { "scenes", { "emerald", "firered" } }, { "pokedex", { "emerald", "firered" } }, { "gps", { "emerald", "firered" } },
  { "optscreen", { "" } }, { "casino", { "firered" } }, { "sfx", { "" } }, { "savefile", GEN3 },
  { "call", { "emerald", "ruby", "firered" } },
  { "title", GEN3 }, { "title_gb", GB },
  { "origin", GB }, { "origin", { "heartgold", "soulsilver", "black", "white" } },
}

local only = {}
for _, a in ipairs(arg or {}) do only[a] = true end
local exe = (arg and arg[-1]) or "luajit"

local failed, ran = {}, 0
local t0 = os.time()
for _, r in ipairs(RUNS) do
  local name, games = r[1], r[2]
  if next(only) == nil or only[name] then
    for _, game in ipairs(games) do
      local cmd = exe .. " " .. T .. name .. "_test.lua" .. (game ~= "" and (" " .. game) or "") .. " 2>&1"
      local p = io.popen(cmd)
      local out = p and p:read("*a") or ""
      if p then p:close() end
      local last = out:match("([^\n]*checks passed[^\n]*)%s*$") or out:match("([^\n]*checks passed[^\n]*)")
      local ok = last ~= nil and not last:find("FAILURE", 1, true) and not out:find("stack traceback", 1, true)
      ran = ran + 1
      print(("%-4s %-11s %-9s %s"):format(ok and "ok" or "FAIL", name, game, last or "(no result: it stopped)"))
      io.stdout:flush()
      if not ok then failed[#failed + 1] = { name = name .. " " .. game, out = out } end
    end
  end
end

print(("%d run, %d failed, %ds"):format(ran, #failed, os.time() - t0))
for _, f in ipairs(failed) do
  print("\n---- " .. f.name)
  local lines = {}
  for line in f.out:gmatch("[^\n]+") do
    if line:find("FAIL", 1, true) or line:find("traceback", 1, true) or line:find("error", 1, true)
      or line:find("checks passed", 1, true) then
      lines[#lines + 1] = line
    end
  end
  print(table.concat(lines, "\n"))
end
os.exit(#failed == 0 and 0 or 1)
