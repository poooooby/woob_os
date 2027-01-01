-- Standalone: luajit mods/woob_os/tests/globals_test.lua (from the gen1recomp root; no cart).
--
-- No source file reads or sets a global of its own: a local used before its line (or one an edit took away) is a nil
-- global, and only fails once that very line runs -- a battle's power-up key, a sheet nobody opened. Read from each
-- file's bytecode, so nothing has to run. And no view or kit gives one name twice: the later takes the earlier's place
-- without a word (the last Ball's key took the caught mark's drawing once).
package.path = "./?.lua;./?/init.lua;" .. package.path
local T = require("tests.modkit")
local util, bit = require("jit.util"), require("bit")
local MOD = "mods/woob_os/"

-- what Lua, LÖVE and the engine's mod environment give
local GIVEN = {}
for w in ([[_G _VERSION arg assert bit collectgarbage coroutine debug dofile error gcinfo getfenv getmetatable io ipairs jit
  load loadfile loadstring love math module newproxy next os package pairs pcall print rawequal rawget rawlen rawset
  require select setfenv setmetatable string table tonumber tostring type unpack utf8 xpcall mod]]):gmatch("%S+") do GIVEN[w] = true end

-- the two instructions' numbers, as this LuaJIT has them
local function op(src)
  local f = assert(loadstring(src))
  for pc = 1, 8 do
    local ins = util.funcbc(f, pc)
    if not ins then break end
    if util.funck(f, -bit.rshift(ins, 16) - 1) == "zz_probe" then return bit.band(ins, 0xff) end
  end
end
local GGET, GSET = op("return zz_probe"), op("zz_probe = 1")
T.check(GGET ~= nil and GSET ~= nil and GGET ~= GSET, "the instructions that read and set a global are known")

local function globals(f, out)
  local pc = 1
  while true do
    local ins = util.funcbc(f, pc)
    if not ins then break end
    local o = bit.band(ins, 0xff)
    if o == GGET or o == GSET then
      local name = util.funck(f, -bit.rshift(ins, 16) - 1)
      if type(name) == "string" and not GIVEN[name] then out[#out + 1] = name .. ":" .. tostring(util.funcinfo(f, pc).currentline) end
    end
    pc = pc + 1
  end
  local i = -1
  while true do
    local ok, k = pcall(util.funck, f, i)
    if not ok or k == nil then break end
    if type(k) == "proto" then globals(k, out) end
    i = i - 1
  end
  return out
end

do
  local probe = globals(assert(loadstring("local function a() return function() return zz_late end end return a")), {})
  T.eq(probe[1], "zz_late:1", "one deep inside a function is found")
end

local files = { MOD .. "main.lua", MOD .. "options.lua" }
local windows = package.config:sub(1, 1) == "\\"
local p = assert(io.popen(windows and ('dir /b /s "' .. (MOD .. "src"):gsub("/", "\\") .. '\\*.lua"') or ('find "' .. MOD .. 'src/" -name "*.lua"')))
for line in p:lines() do files[#files + 1] = (line:gsub("\r", "")) end
p:close()
T.check(#files > 200, "every source file is looked at (" .. #files .. ")")
for _, path in ipairs(files) do
  local f, err = loadfile(path)
  local short = path:gsub("\\", "/"):gsub("^.*/woob_os/", ""):gsub("^.*/wooble_os/", "")
  local found = f and globals(f, {}) or { tostring(err) }
  T.check(#found == 0, short .. ": no global of its own" .. (#found > 0 and " (" .. table.concat(found, ", ") .. ")" or ""))
end
for _, path in ipairs(files) do
  local short = path:gsub("\\", "/"):gsub("^.*/woob_os/", ""):gsub("^.*/wooble_os/", "")
  local f, had, twice = io.open(path, "rb"), {}, {}
  for line in f and f:lines() or function() end do
    local name = line:match("^  function ([VK]%.[%w_]+)%(") or line:match("^  ([VK]%.[%w_]+) = [%a_][%w_]*%s*$")
    if name and had[name] then twice[#twice + 1] = name end
    if name then had[name] = true end
  end
  if f then f:close() end
  if next(had) then T.check(#twice == 0, short .. ": each name once" .. (#twice > 0 and " (" .. table.concat(twice, ", ") .. ")" or "")) end
end
T.finish("woob_os globals")
