-- More Boxes than the game's own on the DS games: WoobleDex's Bigger PC (42 on HeartGold / SoulSilver, 40 on Black /
-- White). The save a game writes keeps its own 18 or 24, so WoobleDex holds the rest apart; they join the player's only
-- between its open() and close(). A PC of our own asks for both: opened with the PC and WoobPad, kept while one of the
-- game's screens is over them (a box renamed there), put away once nothing of ours that shows Boxes is up. A save written
-- meanwhile is WoobleDex's to put right (it takes them out for the writing).
-- The count itself is never kept here: src/gen4/boxes.lua and src/gen5/boxes.lua read the engine's, which follows.
--
--   Mb = moreBoxes(deps)   deps: boxes() -> WoobleDex's exports.boxes | nil ; up() -> something of ours shows Boxes ;
--                          changed() (the models read again) ; log(fmt, ...)
--   Mb.open()              as one of ours opens ; Mb.tick()   every frame ; Mb.isOpen()

return function(deps)
  local Mb = {}
  local with = nil
  local function said(what, err) if deps.log then deps.log("the extra Boxes wouldn't %s: %s", what, tostring(err)) end end

  function Mb.isOpen() return with ~= nil end
  function Mb.open()
    if with then return true end
    local okB, B = pcall(deps.boxes)
    if not (okB and type(B) == "table" and type(B.open) == "function" and type(B.close) == "function") then return false end
    local ok, yes = pcall(B.open)
    if not ok then said("open", yes) return false end
    if yes ~= true then return false end
    with = B
    deps.changed()
    return true
  end
  function Mb.close()
    local B = with
    if not B then return end
    with = nil
    local ok, err = pcall(B.close)
    if not ok then said("close", err) end
    deps.changed()
  end
  function Mb.tick() if with and not deps.up() then Mb.close() end end
  return Mb
end
