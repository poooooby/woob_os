-- Red / Blue / Yellow: Oak takes his parcel whatever else the player has.
--
-- His talk (the engine's data/scripts/oaks_lab.lua and oaks_lab_yellow.lua, as the cartridge's OaksLabOak1Text)
-- asks two things before it looks for the parcel: on Yellow, are two species owned (then he rates the
-- Pokédex), and is there a Poké Ball in the Bag (then "come see me sometimes"). The game itself can't reach
-- either with the parcel in hand -- Viridian's Mart sells nothing until it's delivered, and there's no
-- catching without a Ball -- but ours can: the Mart app sells Poké Balls from the first PC or WoobPad, and
-- R-Bay, the GTS and the Casino's prizes hand out Pokémon. A player with either could never give the parcel,
-- and so never got the Pokédex or past Viridian's old man.
--
-- So while the parcel waits to be handed over, those two questions answer no: the script's verbs
-- `check_item` (for POKE_BALL) and `check_dex_owned` are wrapped once per process (Commands.__woobOsParcel;
-- this instance's impl swapped in), the engine's own answer given first and only then turned. The runner
-- resolves a verb through the live Commands table each row (Commands.resolve), so the wrap is what runs.
-- Nothing else is touched: the Balls and the Pokémon stay, and once the Pokédex is given the script is the
-- game's again.
--
--   Pa = parcel(engine, deps)   deps: log
--   Pa.waiting(ctx) -> the parcel is in the Bag in Oak's lab, his lab battle fought, the Pokédex not given
--   Pa.install() -> true when the verbs are wrapped (game.ready)

local LAB, PARCEL, BALL = "OAKS_LAB", "OAKS_PARCEL", "POKE_BALL"
local VERBS = { "check_item", "check_dex_owned" }

return function(engine, deps)
  deps = deps or {}
  local Pa = {}

  function Pa.waiting(ctx)
    local save = ctx and ctx.save
    local flags, inv = save and save.flags, save and save.inventory
    if type(flags) ~= "table" or type(inv) ~= "table" then return false end
    local ow = ctx.overworld
    local map = ow and ow.map
    -- (the map's id, as the scripts' own show_object / hide_object name it; its def's label is the cartridge's
    -- "OaksLab")
    if not map or map.id ~= LAB then return false end
    if (tonumber(inv[PARCEL]) or 0) <= 0 then return false end
    if not flags.EVENT_BATTLED_RIVAL_IN_OAKS_LAB then return false end
    return not (flags.EVENT_GOT_POKEDEX or flags.EVENT_OAK_GOT_PARCEL or flags.EVENT_PALLET_AFTER_GETTING_POKEBALLS)
  end

  -- (after the engine's own answer: a yes that would keep the parcel from him turned to a no)
  local function answer(verb, ctx, arg)
    if not ctx.lastCheck then return end
    if verb == "check_item" and arg ~= BALL then return end
    if Pa.waiting(ctx) then ctx.lastCheck = false end
  end

  function Pa.install()
    local Commands = engine("src.script.Commands")
    if type(Commands) ~= "table" then return false end
    local w = rawget(Commands, "__woobOsParcel")
    if not w then
      for _, verb in ipairs(VERBS) do
        if type(Commands[verb]) ~= "function" then return false end
      end
      w = { orig = {} }
      Commands.__woobOsParcel = w
      for _, verb in ipairs(VERBS) do
        local orig = Commands[verb]
        w.orig[verb] = orig
        Commands[verb] = function(ctx, arg, ...)
          orig(ctx, arg, ...)
          local impl = w.impl
          if impl and type(ctx) == "table" then
            local ok, err = pcall(impl, verb, ctx, arg)
            if not ok and w.log then w.log("Oak's parcel: %s", tostring(err)) end
          end
        end
      end
    end
    w.impl, w.log = answer, deps.log
    return true
  end

  return Pa
end
