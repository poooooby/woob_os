-- The Photo Album app's model on HeartGold / SoulSilver: the photos taken with Cameron, up to 36. The save keeps no
-- picture: a photo is where it was, when, and who stood there, and the game builds the scene again to look at it
-- (src/core/game4/PhotoAlbum.lua). So does this: the game's own field scene, lent the place in the photo while it's
-- painted, and handed back as it was.
--
--   Ph = photos(host, Gd, deps)   deps.log, deps.place(name) (a translation mod's own place names)
--   Ph.list(s) ; Ph.count(s) ; Ph.CAP ; Ph.remove(s, i) ; Ph.swap(s, a, b)
--   Ph.about(photo) -> { place, day, month, year, mons = { { species, form } .. } }   (kept per photo)
--   Ph.paint(photo, tick) -> true   its scene into the canvas that's set (512 x 384 units) ; false when it can't be
--   Ph.music(photo) ; Ph.music(nil)   the tune of its place, as the game's album plays ; the player's own again

return function(H, Gd, deps)
  deps = deps or {}
  local Ph = { CAP = 36 }
  local engine = H.engine
  local function Album() return engine("src.core.game4.PhotoAlbum") end

  function Ph.list(s)
    local A = Album()
    local ok, got = pcall(A and A.photos or error, s)
    return ok and type(got) == "table" and got or {}
  end
  function Ph.count(s) return #Ph.list(s) end
  function Ph.remove(s, i)
    local list = Ph.list(s)
    return list[i] ~= nil and table.remove(list, i) ~= nil
  end
  function Ph.swap(s, a, b)
    local list = Ph.list(s)
    if a == b or not (list[a] and list[b]) then return false end
    list[a], list[b] = list[b], list[a]
    return true
  end

  local abouts = setmetatable({}, { __mode = "k" })
  function Ph.about(photo)
    local got = abouts[photo]
    if got then return got end
    local M = engine("src.core.game4.Maps")
    local row = M and M.all and M.all[photo.map]
    local place = row and row.section and Gd.text(279, row.section) or ""
    if deps.place then place = deps.place(place) or place end
    got = { place = place, day = tonumber(photo.day) or 1, month = tonumber(photo.month) or 1,
            year = tonumber(photo.year) or 2000, mons = {} }
    for _, mon in ipairs(photo.mons or {}) do
      -- (an Egg keeps its place in the list, but nobody stands there)
      if (tonumber(mon.species) or 0) > 0 then got.mons[#got.mons + 1] = { species = mon.species, form = mon.form } end
    end
    abouts[photo] = got
    return got
  end

  -- ------- the scene
  -- (the player's own progress shows on a map, but not a Gym's puzzle half solved)
  local PUZZLE = { azaleaGym = true, ecruteakGym = true, blackthornGym = true, liftUp = true }
  local function nobody() return {} end
  local function lens() return "photo" end
  local function build(g, photo)
    local A, World = Album(), engine("src.core.game4.World")
    local Grass, Ground = engine("src.core.game4.field.Grass"), engine("src.core.game4.field.Ground")
    if not (A and A.cast and World and Grass and Ground) then return nil end
    local real = g.world
    local who = setmetatable({ map = photo.map, x = photo.x, z = photo.z, dir = "down" },
      { __index = function(_, k) if not PUZZLE[k] then return real.player[k] end end })
    -- (the camera looks between the two who stand together: a tile and a bit to the right)
    local world = setmetatable({ cart = real.cart, random = real.random, matrices = real.matrices, permissions = real.permissions,
      encounters = real.encounters, terrain = real.terrain, events = {}, player = who, quake = { x = 16.3125, y = 0 },
      objects = nobody, camera = lens }, { __index = World })
    local hide, hour = {}, tonumber(photo.hour) or 12
    for _, id in ipairs(photo.hide or {}) do if id > 0 then hide[id] = true end end
    return { photo = photo, world = world, grass = Grass.new(g.cart, world), ground = Ground.new(g.cart, world),
             cast = A.cast(g.player, photo), hour = hour, seconds = (hour * 60 + (tonumber(photo.min) or 0)) * 60, hide = hide }
  end
  local sets, told = setmetatable({}, { __mode = "k" }), false
  local function fail(why)
    if deps.log and not told then
      told = true
      deps.log("a photo can't be drawn: %s", tostring(why))
    end
    return false
  end
  function Ph.paint(photo, tick)
    local g, A = H.game(), Album()
    local scene = g and g.scene
    if not (scene and scene.draw and A and A.draw and g.world) or sets[photo] == false then return false end
    if not sets[photo] then
      local ok, made = pcall(build, g, photo)
      sets[photo] = ok and made or false
      if not sets[photo] then return fail(made) end
    end
    local G = love.graphics
    local world, grass, ground, zoom, was = scene.world, scene.grass, scene.ground, scene.zoom, scene.photo
    local depth = G.getStackDepth()
    local ok, why = pcall(A.draw, g, sets[photo], tick)
    if ok then return true end
    -- (it stopped halfway: the field's scene and the graphics as they were)
    while G.getStackDepth() > depth do G.pop() end
    scene.world, scene.grass, scene.ground, scene.zoom, scene.photo = world, grass, ground, zoom, was
    sets[photo] = false
    return fail(why)
  end

  local playing = false
  function Ph.music(photo)
    local g = H.game()
    if photo then
      if g and g.audio and g.audio.play then
        playing = true
        pcall(function()
          g.audio.override = nil
          g.audio:play(photo.map)
        end)
      end
    elseif playing then
      playing = false
      local Travel = engine("src.core.game4.field.Travel")
      if Travel and Travel.music then pcall(Travel.music, g) end
    end
  end
  return Ph
end
