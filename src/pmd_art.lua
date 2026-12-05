-- The Casino's fighters and racers: sprites cut from PMD SpriteCollab by tools/build_pmd.py (assets/pmd/*.png,
-- src/pmd_data.lua; docs/sprite-credits.md says who drew each). A sheet is loaded the first time it's asked
-- for (nearest filter, for whole-pixel scaling) with a quad for every frame; nil without it (headless, or a
-- key the data doesn't have).
--
--   art = pmdArt(mod, data)
--   art(key) -> { image, rec (the data's record), quads = { [anim] = { quad, ... } } } | nil
--   art.release()   (the window closed: the sheets let go)

return function(mod, data)
  local got = {}
  local function load(key)
    local rec = data and data[key]
    local LG = love and love.graphics
    if not rec or not LG or not LG.newQuad then return false end
    local ok, img = pcall(mod.assets.image, mod.assets, rec.file)
    if not ok or not img or type(img) ~= "userdata" then return false end
    pcall(img.setFilter, img, "nearest", "nearest")
    local iw, ih = img:getDimensions()
    local quads = {}
    for name, a in pairs(rec.anims) do
      local q = {}
      for i = 1, a.n do q[i] = LG.newQuad((i - 1) * a.w, a.y, a.w, a.h, iw, ih) end
      quads[name] = q
    end
    return { image = img, rec = rec, quads = quads }
  end
  local art = setmetatable({}, { __call = function(_, key)
    local e = got[key]
    if e == nil then
      e = load(key)
      got[key] = e
    end
    return e or nil
  end })
  function art.release() got = {} end
  return art
end
