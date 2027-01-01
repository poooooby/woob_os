-- The mod's options as a tree: Modern UI over everything WoobOS puts in place of the game's own screens, Modern Menus
-- (one of them) over its menus.
--
--   Ot = OptionTree(option)                 option(key, default) -> the option's value
--   Ot.on(key, default) -> bool             one of Modern UI's, with Modern UI on
--   Ot.menu(key) -> bool                    one of Modern Menus', with both on
--   Ot.define(mod, rows, leave)             the rows given to the engine, those named in leave (a set) left out
--   Ot.keepNo(game, id, Settings, set)      a Title Menu turned down stays off (at game.ready, once the rows are given)
--
-- An option's visible_if (options.lua) names its parent alone, and the engine's own options screen looks no further:
-- with Modern UI off it would hide Modern Menus (and Battle UI) and leave its switches standing. So while Modern UI is off they name
-- it themselves -- the same tables the engine holds, changed as the option changes, before it makes its rows again.

return function(option)
  local Ot = {}
  function Ot.on(key, default)
    if option("modernUi", true) == false then return false end
    local v = option(key, default)
    return v ~= nil and v ~= false
  end
  function Ot.menu(key) return Ot.on("modernMenus", true) and Ot.on(key, true) end

  local under, heard = {}, false
  function Ot.fit()
    local parent = option("modernUi", true) ~= false and "modernMenus" or "modernUi"
    for _, u in ipairs(under) do u.at.key = parent == "modernUi" and parent or u.key end
  end
  function Ot.define(mod, rows, leave)
    local keep = {}
    under = {}
    for _, r in ipairs(rows) do
      if not (leave and leave[r.key]) then
        keep[#keep + 1] = r
        local c = r.visible_if
        if type(c) == "table" and (c.key == "modernMenus" or c.key == "battleUi") then under[#under + 1] = { at = c, key = c.key } end
      end
    end
    mod.options:define(keep)
    Ot.fit()
    if not heard then
      heard = true
      mod.events:on("mod.options_changed", function(ev)
        if type(ev) == "table" and ev.mod == mod.id and ev.key == "modernUi" then Ot.fit() end
      end)
    end
    return keep
  end

  -- Title Menu is on unless it's turned off. The look's notice (src/notice.lua) stores only the options it changes: one
  -- answered (TOLD) without MARK beside it was answered while Title Menu was off, so nothing stored for it means no, and
  -- that no is stored. set(key, value, game): env.setOption
  local TOLD, MARK = ",newLook-1,", ",titleMenu-1,"
  function Ot.keepNo(game, id, Settings, set)
    local seen = "," .. tostring(Settings and Settings.get("noticesSeen", "") or "") .. ","
    if not seen:find(TOLD, 1, true) or seen:find(MARK, 1, true) then return false end
    local all = type(game) == "table" and type(game.mods) == "table" and game.mods.modOptions or nil
    if type(all) ~= "table" or type(all[id]) == "table" and all[id].titleMenu ~= nil then return false end
    return set("titleMenu", false, game) == true
  end
  return Ot
end
