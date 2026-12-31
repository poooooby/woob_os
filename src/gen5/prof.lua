-- The Professor's PC on Black / White: Professor Juniper's rating of the Pokedex, as the game's own PC gives it
-- (src/core/game5/DexEvaluation.lua's first report: Unova's Pokemon caught, everybody's once the National Pokedex is
-- given), in her own words. src/oak.lua's interface, for src/apps/oak.lua. Read only.
--
--   Ok = prof(host, Gd, dex)     dex() -> src/gen5/dex.lua's
--   more: Ok.title / Ok.said: the words' keys ; Ok.rating(s).total: how many there are to catch

local PC_FLAG = 0x962            -- (the PC has her line from here on)
local REPORT, BANK = 1, 281      -- (the PC's: her lab's ask for others)
local TOTAL, FIRST = 156, 34     -- (the first of its lines)
local LIMITS = { 39, 79, 119, 159, 199, 249, 299, 349, 399, 449, 499, 549, 599, 614, 629, 633 }
local INTRO, HEAD = "a/1/7/0", 46

return function(H, Gd, dex)
  local engine = H.engine
  local Ok = { TOTAL = TOTAL, title = "app.prof", said = "prof.rating", more = "prof.next" }

  function Ok.available(s)
    return s ~= nil and type(s.flags) == "table" and s.flags[PC_FLAG] == true
  end

  function Ok.rating(s)
    local Dx, E, g = dex(), engine("src.core.game5.DexEvaluation"), H.game()
    local out = { seen = 0, caught = 0, words = "", complete = false, map = {}, total = TOTAL, toward = 0 }
    local book = Dx and s and Dx.open(s)
    local list = book and (book.lists.national or book.lists.unova) or {}
    if book and book.lists.national then out.total = Gd.SPECIES elseif #list > 0 then out.total = #list end
    for i = 1, out.total do
      local e = list[i]
      out.map[i] = e and (e.caught and 2 or e.seen and 1) or 0
      if out.map[i] > 0 then out.seen = out.seen + 1 end
      if out.map[i] == 2 then out.caught = out.caught + 1 end
    end
    local ok, line, count, complete = pcall(E and E.report or error, g, REPORT)
    if not ok then return out end
    out.complete = complete == true
    out.words = Gd.clean((tostring(Gd.call(g.text.get, g.text, BANK, line, true) or ""):gsub("{%x+:%d+}", "")))
    if not out.complete then
      local from, to = 0, nil
      for _, limit in ipairs(LIMITS) do
        if count <= limit then to = limit + 1 break end
        from = limit + 1
      end
      if to and to <= out.total then out.toNext, out.toward = to - count, (count - from) / (to - from) end
    end
    return out
  end

  -- (her head and shoulders, from the first pose of the introduction's picture; made once)
  local pic
  function Ok.picture()
    if pic ~= nil then return pic or nil end
    pic = false
    local cart, Lz = Gd.cart(), engine("src.import.gen5.Lz")
    local C, A, Gr, An = engine("src.import.gen5.Composer"), engine("src.import.gen5.Cells"),
      engine("src.import.gen5.Graphics"), engine("src.import.gen5.Animation")
    local ok, err = pcall(function()
      local function read(id) return Lz.decode(cart:member(INTRO, id)) end
      local poses = An.nmar(read(35))
      local data = C.render(Gr.ncgr(read(31)), Gr.nclr(read(34)), A.parse(read(33)), An.nanr(read(30)), An.nmcr(read(36)),
        An.frame(poses, 0, 0).map_index, 0)
      local w = data:getWidth()
      local head = love.image.newImageData(HEAD, HEAD)
      head:paste(data, 0, 0, math.max(0, math.floor((w - HEAD) / 2)), 0, math.min(w, HEAD), math.min(HEAD, data:getHeight()))
      pic = love.graphics.newImage(head)
      pic:setFilter("nearest", "nearest")
      data:release()
      head:release()
    end)
    if not ok then H.warn("the Professor's picture: %s", tostring(err)) end
    return pic or nil
  end

  return Ok
end
