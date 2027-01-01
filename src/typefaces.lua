-- WoobOS's typefaces (Settings > Display > Typeface): Rubik while none was chosen, Inter (every language behind it:
-- what a face gives way to in a language it can't write) and the others in assets/fonts (made by
-- tools/build_fonts.py; each SIL Open Font License 1.1, credited in the README). A typeface other than Inter is
-- offered only while it has every letter the chosen language's words use (`covers`); a saved one that doesn't is Inter
-- until a language it has is chosen again. Inter is always offered (the engine's Plain Pixel fills in its kana, as
-- before). Anything a face lacks (arrows and such) comes from Inter, then Plain Pixel (`fallback`).
--
--   Tf = typefaces(deps)   deps: path(rel) -> the mod's file's path ; setting(key, default) ; code() -> the language ;
--                                raw(code) -> its words { key = text } ; log(fmt, ...)
--   Tf.FACES ; Tf.byId[id] ; Tf.names[id] -> its name as Settings shows it (short) ; Tf.id() -> the face in use ;
--   Tf.choices() -> the ids offered for the language (kept per language: a draw may call it) ; Tf.covers(id, code) ;
--   Tf.fontFile(bold) -> its file's path (nil: no bold of its own) ; Tf.letters(code) ; Tf.forget() (tests)
--   Tf.money() -> has the face in use a Pokédollar sign of its own ; Tf.metrics() -> ascent, height (em) ; Tf.fallback(font, px, exact, bold) ; Tf.refresh() -> true when the face in
--   use changed (the kit's fonts made again then) ; Tf.coverWith(fn) (tests: fn(face, letters) -> bool)

return function(deps)
  local Tf = {}
  -- (ascent and height in em, as LÖVE measures them: the kit lifts a face's text and steps its lines to Inter's.
  -- `part`: its bold leaves out letters its regular has -- Galmuri11's the kanji and Hangul -- and gives way to that first)
  local FACES = {
    { id = "inter", name = "Inter", dir = "inter", regular = "Inter-Regular.ttf", bold = "Inter-SemiBold.ttf",
      asc = 0.97, h = 1.21 },
    { id = "galmuri", name = "Galmuri11", dir = "galmuri", regular = "Galmuri11-Regular.ttf",
      bold = "Galmuri11-SemiBold.ttf", part = true, asc = 0.97, h = 1.21 },
    { id = "dotgothic", name = "DotGothic16", short = "DotGothic", dir = "dotgothic16", regular = "DotGothic16-Regular.ttf",
      asc = 1.16, h = 1.45, money = false },
    { id = "nunito", name = "Nunito", dir = "nunito", regular = "Nunito-Regular.ttf", bold = "Nunito-SemiBold.ttf",
      asc = 1.02, h = 1.36 },
    { id = "rubik", name = "Rubik", dir = "rubik", regular = "Rubik-Regular.ttf", bold = "Rubik-SemiBold.ttf",
      asc = 0.94, h = 1.19 },
    { id = "lexend", name = "Lexend", dir = "lexend", regular = "Lexend-Regular.ttf", bold = "Lexend-SemiBold.ttf",
      asc = 1.0, h = 1.25 },
  }
  Tf.FACES = FACES
  local byId, names = {}, {}
  for _, f in ipairs(FACES) do byId[f.id], names[f.id] = f, f.short or f.name end
  Tf.byId, Tf.names = byId, names
  -- (a saved id that means another face: the one it means is saved in its place, in the theme's own notes too, so
  -- that leaving a Retro theme still gives the player's face back)
  local MEANS = { pixelify = "galmuri" }
  if deps.setting and deps.save then
    for _, key in ipairs({ "typeface", "typefaceAuto", "typefaceBack" }) do
      local id = MEANS[deps.setting(key, "")]
      if id then deps.save(key, id) end
    end
  end
  -- (BASE: Inter, the face with every language behind it, the one a face lacking the language's letters gives way
  -- to; DEFAULT: the face in use while none was chosen -- Rubik, rounder, nearer the newer games' own)
  local BASE = "inter"
  local DEFAULT = "rubik"
  Tf.DEFAULT = DEFAULT
  local PLAIN = "assets/fonts/plainpixel/PlainPixel-Regular.ttf"

  local function log(...) if deps.log then pcall(deps.log, ...) end end
  local function fileOf(face, bold)
    local name = bold and face.bold or (not bold and face.regular) or nil
    if not name then return nil end
    local rel = "assets/fonts/" .. face.dir .. "/" .. name
    if deps.path then
      local ok, p = pcall(deps.path, rel)
      if ok and type(p) == "string" then return p end
    end
    return rel
  end

  -- ------- what a language needs: the letters its words use (ASCII letters and digits, accented Latin, Greek,
  -- Cyrillic, kana, CJK, Hangul; not punctuation or signs: those come from the fallback)
  local function letter(cp)
    return (cp >= 48 and cp <= 57) or (cp >= 65 and cp <= 90) or (cp >= 97 and cp <= 122)
      or (cp >= 0xC0 and cp <= 0x24F and cp ~= 0xD7 and cp ~= 0xF7)
      or (cp >= 0x370 and cp <= 0x4FF) or (cp >= 0x3041 and cp <= 0x30FF) or (cp >= 0x4E00 and cp <= 0x9FFF)
      or (cp >= 0xAC00 and cp <= 0xD7AF)
  end
  local lettersOf = {}
  local function letters(code)
    local got = lettersOf[code]
    if got then return got end
    local seen, list = {}, {}
    local ok, words = pcall(deps.raw or error, code)
    for _, s in pairs(ok and type(words) == "table" and words or {}) do
      if type(s) == "string" then
        for ch in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
          if not seen[ch] then
            seen[ch] = true
            local cp = utf8 and utf8.codepoint and select(2, pcall(utf8.codepoint, ch)) or nil
            if type(cp) ~= "number" then
              -- (LuaJIT: no utf8 library; decode by hand)
              local b1, b2, b3, b4 = ch:byte(1, 4)
              if #ch == 1 then cp = b1
              elseif #ch == 2 then cp = (b1 - 192) * 64 + (b2 - 128)
              elseif #ch == 3 then cp = ((b1 - 224) * 64 + (b2 - 128)) * 64 + (b3 - 128)
              else cp = (((b1 - 240) * 64 + (b2 - 128)) * 64 + (b3 - 128)) * 64 + (b4 - 128) end
            end
            if letter(cp) then list[#list + 1] = ch end
          end
        end
      end
    end
    got = table.concat(list)
    lettersOf[code] = got
    return got
  end
  Tf.letters = letters

  -- (has the face every letter: its regular file's rasterizer asked once per face and language)
  local coverFn = function(face, need)
    local lf = love and love.font
    if not (lf and lf.newRasterizer) then return false end
    local ok, r = pcall(lf.newRasterizer, fileOf(face, false), 12)
    if not (ok and r and r.hasGlyphs) then return false end
    local okH, yes = pcall(r.hasGlyphs, r, need)
    if r.release then pcall(r.release, r) end
    return okH and yes == true
  end
  function Tf.coverWith(fn) coverFn = fn end
  local covered = {}
  function Tf.covers(id, code)
    if id == BASE then return true end
    local face = byId[id]
    if not face then return false end
    code = code or (deps.code and deps.code()) or "en"
    local key = id .. "|" .. code
    local v = covered[key]
    if v == nil then
      local ok, yes = pcall(coverFn, face, letters(code))
      v = ok and yes == true
      covered[key] = v
    end
    return v
  end
  local choicesOf = {}
  function Tf.choices()
    local code = (deps.code and deps.code()) or "en"
    local list = choicesOf[code]
    if not list then
      list = {}
      for _, f in ipairs(FACES) do if Tf.covers(f.id, code) then list[#list + 1] = f.id end end
      choicesOf[code] = list
    end
    return list
  end
  -- (tests: after swapping coverWith)
  function Tf.forget() covered, choicesOf, lettersOf = {}, {}, {} end

  -- ------- the face in use
  local current = BASE
  -- (Tf.force(id | nil): that face whatever the setting, nothing saved -- the showcase's SHOWCASE_FACE)
  local forced = nil
  function Tf.force(id) forced = id end
  local function wanted()
    local id = forced or (deps.setting and deps.setting("typeface", DEFAULT)) or DEFAULT
    if not byId[id] then id = DEFAULT end
    if id ~= BASE and not Tf.covers(id) then return BASE end
    return id
  end
  function Tf.refresh()
    local id = wanted()
    if id == current then return false end
    current = id
    return true
  end
  function Tf.id() return current end
  -- the theme's say: a style comes in a face of its own -- the Retro themes a pixel one, HeartGold / SoulSilver's the
  -- round Nunito, Black / White's Lexend. Tf.themeChanged(style) (K.style()), whenever the theme is applied,
  -- -> true when the face in use changed. Nothing on the first call (the game loading) or while a face is forced.
  -- Into a styled theme with Rubik (none chosen) or Inter: its face (Retro: Galmuri11, which writes every language here;
  -- DotGothic16 where a language file brings kanji Galmuri11's file leaves out)
  -- is saved, kept as `typefaceAuto`, the face it replaced as `typefaceBack`; out of one: that face again only if
  -- the face is still the one this set (a pixel face the player chose stays).
  local STYLE_FACE = { retro = { "galmuri", "dotgothic" }, johto = { "nunito" }, unova = { "lexend" } }
  local function faceOf(style)
    for _, id in ipairs(STYLE_FACE[style] or {}) do if Tf.covers(id) then return id end end
    return nil
  end
  local last = nil
  function Tf.themeChanged(style)
    style = style == true and "retro" or style or false
    if forced or not (deps.save and deps.setting) then
      last = style
      return false
    end
    -- (the first time since the game started: against the style of last time, kept in "typefaceStyle" -- a theme picked
    -- in MODS before any screen of ours had drawn brings its face too. Never kept: Retro is as it was left)
    if last == nil then
      last = deps.setting("typefaceStyle", style == "retro" and "retro" or "")
      if last == "" then last = false end
    end
    if style == last then return false end
    last = style
    deps.save("typefaceStyle", style or "")
    local cur = deps.setting("typeface", DEFAULT)
    -- (out of the last style: the face it replaced, if its own is still the one in use)
    local auto = deps.setting("typefaceAuto", "")
    if auto ~= "" then
      if cur == auto then
        local back = deps.setting("typefaceBack", DEFAULT)
        cur = byId[back] and back or DEFAULT
        deps.save("typeface", cur)
      end
      deps.save("typefaceAuto", "")
    end
    local id = (cur == DEFAULT or cur == BASE) and faceOf(style) or nil
    if id then
      deps.save("typeface", id)
      deps.save("typefaceAuto", id)
      deps.save("typefaceBack", cur)
    end
    return Tf.refresh()
  end
  -- (a theme only being tried: the face it would come in, nothing saved ; nil: the real one again -> did it change)
  function Tf.try(style)
    local id = nil
    if style ~= nil and deps.setting then
      style = style == true and "retro" or style
      local cur = deps.setting("typeface", DEFAULT)
      if cur ~= "" and cur == deps.setting("typefaceAuto", "") then
        local back = deps.setting("typefaceBack", DEFAULT)
        cur = byId[back] and back or DEFAULT
        id = cur
      end
      if cur == DEFAULT or cur == BASE then id = faceOf(style) or id end
    end
    forced = id
    return Tf.refresh()
  end
  function Tf.fontFile(bold) return fileOf(byId[current], bold) end
  function Tf.money() return byId[current].money ~= false end
  function Tf.metrics()
    local f = byId[current]
    return f.asc, f.h
  end

  -- ------- what a face lacks: its own regular (a bold in part), Inter (of the same weight), then the engine's Plain
  -- Pixel (kana for Inter)
  local made, missing = {}, {}
  -- (a font file's bytes, read once and shared by every size made from it: a path read the whole face from disk for
  -- each size, and each font kept its own copy -- Plain Pixel alone is 1.7 MB)
  local datas = {}
  local function dataOf(path)
    local d = datas[path]
    if d == nil then
      d = false
      if deps.fontData then
        local ok, got = pcall(deps.fontData, path)
        if ok and got then d = got end
      end
      datas[path] = d
    end
    return d or nil
  end
  local function fontAt(path, size, exact)
    local key = path .. "|" .. (exact and -size or size)
    local f = made[key]
    if f == nil then
      local ok, got
      local src = dataOf(path) or path
      if exact then ok, got = pcall(love.graphics.newFont, src, size, "normal", 1)
      else ok, got = pcall(love.graphics.newFont, src, size) end
      f = ok and got or false
      made[key] = f
      if not f and not missing[path] then
        missing[path] = true
        log("a fallback font won't load: %s", tostring(path))
      end
    end
    return f or nil
  end
  function Tf.fallback(font, px, exact, bold)
    if not (font and font.setFallbacks and love and love.graphics) then return end
    local size = math.max(6, math.floor(px + 0.5))
    local plain = fontAt(PLAIN, size, exact)
    local inter = current ~= BASE and fontAt(fileOf(byId[BASE], bold and true or false), size, exact) or nil
    local own = bold and byId[current].part and fontAt(fileOf(byId[current], false), size, exact) or nil
    if own and inter and plain then pcall(font.setFallbacks, font, own, inter, plain)
    elseif inter and plain then pcall(font.setFallbacks, font, inter, plain)
    elseif inter or plain then pcall(font.setFallbacks, font, inter or plain) end
  end

  -- can one letter be drawn at all (by Inter or the engine's own, one of which is behind every face) ; true where
  -- it can't be told
  local canDraw = {}
  function Tf.has(ch)
    local v = canDraw[ch]
    if v == nil then
      v = false
      for i = 1, 2 do
        local f = fontAt(i == 1 and fileOf(byId[BASE], false) or PLAIN, 12)
        local ok, got = pcall(function() return f.hasGlyphs == nil or f:hasGlyphs(ch) end)
        if not f or not ok or got then v = true break end
      end
      canDraw[ch] = v
    end
    return v
  end

  Tf.refresh()
  return Tf
end
