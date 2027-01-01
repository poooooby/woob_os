-- WoobOS's words, by language: lang/<code>.lua files, lang/en.lua the master (every key; what
-- any other language leaves out). Each file is data only, loaded with an empty environment, so a
-- file a player drops in can return words and do nothing else.
--
--   T = i18n(deps)   deps: read(path) -> source ; list(dir) -> names ; log(fmt, ...)
--   T(key) -> the word (the language, then English, then the key itself; no garbage: a draw may call it)
--   T.f(key, ...) -> string.format of it (an action, not a draw: it makes a string)
--   T.list(spec) -> spec translated: a list of keys -> their words; a list of { cap, key } (the
--       button hints) -> { cap, word }; kept per spec and language, so a draw may call it
--   T.languages() -> { { code, name } }, English first ; T.set(code) -> true | false ; T.code()
--   T.has(key) (English has it)
--   T.titled(name) -> a name in the game's capitals in a name's case (the one way every model does it)
--   T.called(name, own) -> what a Pokémon is called: the species' own name (`own`) titled, a nickname as it was given
--   T.place(name) -> a place's name, titled, in a translation mod's words where one has it (the engine's catalogue
--       of strings, keyed by the game's English: T.strings() -> src.core.Strings, set by main.lua)
--   T.unshout(text) -> a sentence's shouted names alone in a name's case
--   T.told(text) -> what the game tells of a thing (an item, a move): on one line, unshouted
--   T.commas(n) -> a whole number with its thousands grouped, "1,234,567"

-- (a word of a name: an abbreviation -- HP, PP, TM, HM -- or one with a digit -- TM24, HM01 -- kept as it is)
local TITLE_KEEP = { HP = true, PP = true, TM = true, HM = true }
-- (small letters, the accented Latin ones too: UTF-8's C3 80..9E -> C3 A0..BE, but the multiplication sign; and
-- C5 92, the OE. A C3 or a C5 only ever starts a letter, so no other script's bytes are touched)
local function low(ch)
  local c = ch:byte()
  return c == 151 and "\195\151" or "\195" .. string.char(c + 32)
end
local function lower(s)
  return (s:lower():gsub("\195([\128-\158])", low):gsub("\197\146", "\197\147"))
end
local function titleWord(w)
  if TITLE_KEEP[w] or w:find("%d") then return w end
  -- (an article run on, "L'OCEANE", "D'ALPHA": the name's own first letter big too)
  local art, name = w:match("^(%a')([%a\195\197].*)$")
  if not art then art, name = w:match("^(%a\226\128\153)([%a\195\197].*)$") end
  if art then return art .. titleWord(name) end
  -- (the first letter whole: two bytes for an accented one, "ILE" spelled with its accent)
  local n = w:find("^[\195\197]") and 2 or 1
  return w:sub(1, n) .. lower(w:sub(n + 1))
end
-- "PEWTER CITY" -> "Pewter City", "POKéMON LEAGUE" -> "Pokémon League" (é inside a word: a byte past 127 is part of
-- it), "TM24 THUNDERBOLT" -> "TM24 Thunderbolt", "HO-OH" -> "Ho-Oh", "MR. MIME" -> "Mr. Mime", "PROF.ELM" ->
-- "Prof.Elm", "FARFETCH'D" -> "Farfetch'd"; a name with small letters already (a language mod's) left as it is
local function titled(s)
  s = tostring(s or "")
  if s:find("%l") then return s end
  return (s:gsub("[%a\128-\255][%w'\128-\255]*", titleWord))
end
-- (the shouted names in a text -- BULBASAUR, POKéMON -- in a name's case; HP, PP, TM, HM and lone letters kept)
local function unshout(text)
  return (text:gsub("[%a\195\128-\191]+", function(w)
    if w:find("%l") or #w < 2 or (#w == 2 and w:find("^\195")) then return w end
    return titleWord(w)
  end))
end

-- 1234567 -> "1,234,567" (a whole number, its thousands grouped)
local function commas(n)
  local s = tostring(math.floor(tonumber(n) or 0))
  repeat
    local k
    s, k = s:gsub("^(%-?%d+)(%d%d%d)", "%1,%2")
  until k == 0
  return s
end

return function(deps)
  local langs, cur, en = {}, nil, nil
  local cache = setmetatable({}, { __mode = "k" })

  -- a data file: `return { ... }`, run with nothing in reach
  local function loadData(source, name)
    if type(source) ~= "string" then return nil, "missing" end
    local env = {}
    local chunk, err = load(source, "@" .. name, "t", env)
    if not chunk then return nil, err end
    if setfenv then setfenv(chunk, env) end
    local ok, data = pcall(chunk)
    if not ok then return nil, data end
    if type(data) ~= "table" then return nil, "it doesn't return a table" end
    return data
  end

  local function scan()
    local names = {}
    local ok, got = pcall(deps.list, "lang")
    if ok and type(got) == "table" then names = got end
    for _, file in ipairs(names) do
      local code = type(file) == "string" and file:match("^([%w_%-]+)%.lua$")
      if code then
        local okR, source = pcall(deps.read, "lang/" .. file)
        local data, err = loadData(okR and source or nil, "lang/" .. file)
        if data and type(data.strings) == "table" then
          local strings = {}
          for k, v in pairs(data.strings) do
            if type(k) == "string" and type(v) == "string" then strings[k] = v end
          end
          langs[code] = { code = code, name = type(data.name) == "string" and data.name or code, strings = strings }
        elseif deps.log then
          deps.log("lang/%s was skipped: %s", file, tostring(err or "no strings table"))
        end
      end
    end
    en = langs.en or { code = "en", name = "English", strings = {} }
    langs.en = en
    cur = en
  end
  scan()

  local T = {}
  T.loadData = loadData
  setmetatable(T, { __call = function(_, key)
    local s = cur.strings[key]
    if s == nil then s = en.strings[key] end
    if s == nil then return key end
    return s
  end })

  function T.f(key, ...)
    local ok, s = pcall(string.format, T(key), ...)
    if ok then return s end
    -- (a translation whose %s don't match: the English)
    ok, s = pcall(string.format, en.strings[key] or key, ...)
    return ok and s or key
  end

  function T.has(key) return en.strings[key] ~= nil end
  T.titled = titled
  function T.called(name, own)
    name = tostring(name or "")
    return own ~= nil and name == tostring(own) and titled(name) or name
  end
  T.unshout = unshout
  function T.told(text)
    return unshout((tostring(text or ""):gsub("\\[nlp]", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")))
  end
  function T.place(name)
    name = tostring(name or "")
    local S = T.strings and T.strings()
    if S and name ~= "" then
      local ok, got = pcall(S.lookup, name)
      -- (Gold / Silver / Crystal's names carry the town map's line break: a translation may list them without it)
      if ok and got == name and name:find("\n", 1, true) then
        ok, got = pcall(S.lookup, (name:gsub("%s*\n%s*", " ")))
      end
      if ok and type(got) == "string" and got ~= "" then name = got end
    end
    return titled((name:gsub("%s*\n%s*", " ")))
  end
  T.commas = commas
  function T.code() return cur.code end

  function T.set(code)
    local l = langs[code]
    if not l then return false end
    cur = l
    return true
  end

  function T.languages()
    local out = {}
    for code, l in pairs(langs) do out[#out + 1] = { code = code, name = l.name } end
    table.sort(out, function(a, b)
      if (a.code == "en") ~= (b.code == "en") then return a.code == "en" end
      return a.code < b.code
    end)
    return out
  end
  -- (tests: a language's own words, without English under them)
  function T.raw(code) return langs[code] and langs[code].strings or nil end

  function T.list(spec)
    local byLang = cache[spec]
    if not byLang then
      byLang = {}
      cache[spec] = byLang
    end
    local out = byLang[cur]
    if not out then
      out = {}
      for i, e in ipairs(spec) do
        if type(e) == "table" then out[i] = { e[1], T(e[2]) } else out[i] = T(e) end
      end
      byLang[cur] = out
    end
    return out
  end

  return T
end
