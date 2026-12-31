-- The OPTIONS screen, modern, on Black / White: src/gen4/options.lua's (its header) over this game's own controller
-- (menu row 5, src.core.game5.Recomp). Here it's part of an event, which waits for ours (src/gen5/menus.lua), so what
-- comes after it is told, not done: `model.how` "launcher" | "field" (a mod's row that leaves the menu) | nil, the menu
-- again. The Unova page (C-Gear, microphone, donor check) is the game's, put up over ours.
return function(under)
  return function(H, Os, deps)
    deps.port = {
      recomp = "src.core.game5.Recomp",
      -- a page of the game's: on its own OPTIONS mode while it's up
      lend = function(g, own) g.mode, g.optionsPage = "options", own end,
      back = function(g, under_) g.mode, g.optionsPage = under_ or "field", nil end,
      leave = function(model, id) model.how = id == "launcher" and "launcher" or "field" end,
    }
    return under(H, Os, deps)
  end
end
