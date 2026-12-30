-- Another mod asking the player for a Pokemon (exports.boxes, every game; DEVELOPMENT.md "Choosing a Pokemon for another
-- mod"): our Boxes window full screen, the party and every box, nothing in the save changed.
--
--   exports.boxes = pick({ shell = fn -> Sh, apps, session = fn, warn })
--   .pick(session | nil, { title, prompt, party = false (the boxes alone, as the game's Withdraw),
--       can = function(mon) -> ok[, why], onSelect = function(mon), onClose = function(picked) })
--     -> true when it opened (false: the Desktop option is off, something of ours is already up: the caller's own screen
--     then) ; a Pokemon is the game's own record, as its save has it
--   .isOpen()

return function(deps)
  local picking = nil
  local function pick(s, o)
    local Sh = deps.shell()
    if picking or type(o) ~= "table" or not (Sh and Sh.enabled()) then return false end
    local app = deps.apps.byId("storage")
    if not (app and app.window) then return false end
    s = s or deps.session()
    if not s then return false end
    local rec = {}
    local spec = { title = o.title, prompt = o.prompt, party = o.party, can = o.can, onSelect = function(mon)
      rec.picked = true
      if o.onSelect then o.onSelect(mon) end
    end }
    picking = rec
    local ok, opened = pcall(Sh.openFull, "storage", s, function()
      if picking == rec then picking = nil end
      if o.onClose then
        local okC, err = pcall(o.onClose, rec.picked == true)
        if not okC then deps.warn("a pick's onClose failed: %s", tostring(err)) end
      end
    end, nil, { pick = spec, backKey = "hint.back" })
    if ok and opened then return true end
    if not ok then deps.warn("the Boxes couldn't open to choose: %s", tostring(opened)) end
    if picking == rec then picking = nil end
    return false
  end
  return { pick = pick, isOpen = function() return picking ~= nil end }
end
