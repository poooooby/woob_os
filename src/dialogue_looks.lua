-- Whose words they are, to look at: a dialogue box's scene and colours for each kind of trainer (drawn by
-- src/apps/dialogue_view.lua, the scenes in src/dialogue_shaders.lua; who's talking is src/dialogue.lua's to find).
--
--   L.of(key) -> look   scene, c1, c2 (its colours) ; edge (the frame and the name's plate) ; top, foot (a paper of
--     its own, whatever the theme: dark) ; mark (a type's number, its symbol) ; letter ; live: its scene moves
--   L.CLASS[TRAINER_CLASS_...] -> a key ; L.GFX[a sprite's name after OBJ_EVENT_GFX_] -> a key ; L.leader(type's
--     number), L.elite(type's number) -> a Gym Leader's, an Elite Four member's key
--
-- What moves is for the people who matter: Gym Leaders, the Elite Four, the Champion, the rivals, the teams. Everybody
-- else's scene is the same picture held still.
--
-- Class names, not numbers: a class's number differs from game to game (the engine's constants give this game's).

local LOOK = {
  -- Gym Leaders, by their Pokémon's type
  g_normal = { scene = "brush", c1 = { 176, 164, 150 }, c2 = { 118, 108, 104 }, edge = { 146, 134, 122 }, mark = 0 },
  g_fighting = { scene = "brush", c1 = { 222, 84, 44 }, c2 = { 128, 40, 34 }, edge = { 204, 70, 38 }, mark = 1 },
  g_flying = { scene = "wind", c1 = { 96, 164, 238 }, c2 = { 178, 214, 255 }, edge = { 82, 134, 226 }, mark = 2 },
  g_poison = { scene = "ooze", c1 = { 150, 62, 190 }, c2 = { 214, 132, 240 }, edge = { 150, 62, 190 }, mark = 3 },
  g_ground = { scene = "rock", c1 = { 206, 160, 84 }, c2 = { 160, 112, 62 }, edge = { 190, 134, 52 }, mark = 4 },
  g_rock = { scene = "rock", c1 = { 184, 158, 108 }, c2 = { 134, 116, 92 }, edge = { 164, 128, 64 }, mark = 5 },
  g_bug = { scene = "grass", c1 = { 146, 190, 40 }, c2 = { 96, 150, 44 }, edge = { 124, 170, 24 }, mark = 6 },
  g_ghost = { scene = "mist", c1 = { 104, 78, 176 }, c2 = { 178, 150, 236 }, edge = { 108, 80, 180 }, mark = 7 },
  g_steel = { scene = "scales", c1 = { 128, 148, 172 }, c2 = { 180, 196, 214 }, edge = { 104, 126, 154 }, mark = 8 },
  g_fire = { scene = "flame", c1 = { 236, 58, 24 }, c2 = { 255, 170, 30 }, edge = { 232, 72, 24 }, mark = 10 },
  g_water = { scene = "water", c1 = { 28, 122, 232 }, c2 = { 92, 196, 246 }, edge = { 24, 112, 226 }, mark = 11 },
  g_grass = { scene = "grass", c1 = { 72, 184, 70 }, c2 = { 36, 138, 78 }, edge = { 44, 160, 62 }, mark = 12 },
  g_electric = { scene = "bolt", c1 = { 255, 220, 96 }, c2 = { 255, 184, 0 }, edge = { 236, 168, 0 }, mark = 13 },
  g_psychic = { scene = "ripple", c1 = { 242, 82, 150 }, c2 = { 166, 100, 240 }, edge = { 230, 58, 130 }, mark = 14 },
  g_ice = { scene = "snow", c1 = { 118, 206, 232 }, c2 = { 186, 234, 250 }, edge = { 62, 176, 212 }, mark = 15 },
  g_dragon = { scene = "scales", c1 = { 82, 78, 220 }, c2 = { 136, 90, 240 }, edge = { 86, 76, 222 }, mark = 16 },
  g_dark = { scene = "mist", c1 = { 74, 62, 84 }, c2 = { 142, 116, 142 }, edge = { 88, 72, 92 }, mark = 17 },
  -- the league: a dark paper of their own
  e_dark = { scene = "mist", c1 = { 120, 34, 58 }, c2 = { 220, 78, 92 }, edge = { 214, 52, 74 }, mark = 17, top = { 40, 20, 34 }, foot = { 18, 10, 20 } },
  e_ghost = { scene = "mist", c1 = { 96, 62, 190 }, c2 = { 176, 132, 255 }, edge = { 150, 96, 250 }, mark = 7, top = { 38, 26, 72 }, foot = { 18, 12, 38 } },
  e_ice = { scene = "snow", c1 = { 48, 126, 186 }, c2 = { 120, 206, 244 }, edge = { 84, 196, 240 }, mark = 15, top = { 18, 44, 76 }, foot = { 10, 22, 44 } },
  e_dragon = { scene = "scales", c1 = { 66, 62, 196 }, c2 = { 138, 84, 236 }, edge = { 128, 104, 255 }, mark = 16, top = { 28, 26, 78 }, foot = { 14, 12, 40 } },
  e_fighting = { scene = "brush", c1 = { 206, 74, 34 }, c2 = { 120, 34, 28 }, edge = { 236, 98, 50 }, mark = 1, top = { 56, 24, 20 }, foot = { 28, 12, 12 } },
  e_poison = { scene = "ooze", c1 = { 130, 48, 170 }, c2 = { 206, 116, 236 }, edge = { 190, 92, 230 }, mark = 3, top = { 46, 20, 62 }, foot = { 24, 10, 34 } },
  e_psychic = { scene = "ripple", c1 = { 206, 62, 142 }, c2 = { 186, 126, 255 }, edge = { 236, 96, 176 }, mark = 14, top = { 58, 22, 58 }, foot = { 28, 12, 34 } },
  elite = { scene = "rays", c1 = { 116, 74, 214 }, c2 = { 214, 178, 255 }, edge = { 158, 110, 250 }, top = { 38, 26, 72 }, foot = { 18, 12, 38 } },
  champion = { scene = "rays", c1 = { 196, 132, 24 }, c2 = { 255, 220, 110 }, edge = { 236, 180, 48 }, top = { 58, 42, 18 }, foot = { 26, 18, 8 } },
  -- the teams
  rocket = { scene = "brush", c1 = { 214, 26, 40 }, c2 = { 78, 78, 90 }, edge = { 226, 34, 46 }, letter = "R", top = { 40, 40, 48 }, foot = { 16, 16, 22 } },
  aqua = { scene = "water", c1 = { 22, 92, 196 }, c2 = { 46, 156, 226 }, edge = { 46, 142, 240 }, top = { 18, 40, 82 }, foot = { 8, 16, 38 } },
  magma = { scene = "flame", c1 = { 206, 26, 24 }, c2 = { 255, 136, 20 }, edge = { 240, 62, 40 }, top = { 72, 20, 22 }, foot = { 32, 8, 12 } },
  plasma = { scene = "scales", c1 = { 66, 122, 176 }, c2 = { 196, 208, 222 }, edge = { 96, 164, 214 }, letter = "P", top = { 26, 34, 52 }, foot = { 10, 14, 26 } },
  -- (N: the green of his hair, and the wind)
  n = { scene = "wind", c1 = { 58, 158, 112 }, c2 = { 186, 226, 190 }, edge = { 60, 164, 110 }, top = { 20, 48, 42 }, foot = { 10, 24, 24 } },
  rival = { scene = "brush", c1 = { 255, 128, 28 }, c2 = { 40, 110, 214 }, edge = { 246, 116, 20 } },
  -- everybody else, by what they're about
  bug = { scene = "grass", c1 = { 150, 192, 52 }, c2 = { 104, 156, 56 }, edge = { 116, 160, 34 }, still = true },
  outdoors = { scene = "grass", c1 = { 96, 186, 92 }, c2 = { 56, 146, 92 }, edge = { 52, 152, 80 }, still = true },
  water = { scene = "water", c1 = { 30, 158, 214 }, c2 = { 116, 214, 238 }, edge = { 22, 146, 202 }, still = true },
  mountain = { scene = "rock", c1 = { 176, 148, 112 }, c2 = { 132, 124, 104 }, edge = { 150, 112, 72 }, still = true },
  fighter = { scene = "brush", c1 = { 214, 96, 62 }, c2 = { 132, 78, 72 }, edge = { 200, 78, 48 }, still = true },
  spirit = { scene = "mist", c1 = { 146, 98, 192 }, c2 = { 204, 160, 230 }, edge = { 138, 82, 186 }, still = true },
  mind = { scene = "ripple", c1 = { 226, 104, 168 }, c2 = { 170, 122, 226 }, edge = { 208, 76, 150 }, still = true },
  sky = { scene = "wind", c1 = { 108, 172, 240 }, c2 = { 184, 218, 255 }, edge = { 78, 142, 226 }, still = true },
  science = { scene = "circuit", c1 = { 20, 166, 160 }, c2 = { 96, 230, 200 }, edge = { 0, 150, 146 }, still = true },
  street = { scene = "flame", c1 = { 206, 72, 56 }, c2 = { 246, 162, 74 }, edge = { 190, 60, 50 }, still = true },
  rich = { scene = "argyle", c1 = { 206, 168, 88 }, c2 = { 150, 58, 82 }, edge = { 188, 144, 56 }, still = true },
  school = { scene = "notebook", c1 = { 92, 150, 226 }, c2 = { 236, 98, 98 }, edge = { 70, 132, 216 }, still = true },
  music = { scene = "bolt", c1 = { 214, 130, 240 }, c2 = { 160, 70, 226 }, edge = { 166, 82, 222 }, still = true },
  dragon = { scene = "scales", c1 = { 100, 96, 214 }, c2 = { 146, 112, 232 }, edge = { 96, 88, 206 }, still = true },
  ace = { scene = "rays", c1 = { 74, 132, 226 }, c2 = { 160, 206, 255 }, edge = { 48, 112, 216 }, still = true },
}

local CLASS = {}
local function put(key, names) for n in names:gmatch("%S+") do CLASS["TRAINER_CLASS_" .. n] = key end end
put("champion", "CHAMPION RS_CHAMPION")
put("rival", "RIVAL RIVAL_EARLY RIVAL_LATE")
put("rocket", "TEAM_ROCKET BOSS")
put("elite", "SALON_MAIDEN DOME_ACE PALACE_MAVEN ARENA_TYCOON FACTORY_HEAD PIKE_QUEEN PYRAMID_KING")
put("aqua", "TEAM_AQUA AQUA_ADMIN AQUA_LEADER")
put("magma", "TEAM_MAGMA MAGMA_ADMIN MAGMA_LEADER")
put("bug", "BUG_CATCHER RS_BUG_CATCHER BUG_MANIAC")
put("outdoors", "CAMPER PICNICKER RS_CAMPER RS_PICNICKER PKMN_RANGER RS_PKMN_RANGER POKEMON_RANGER AROMA_LADY RS_AROMA_LADY PKMN_BREEDER RS_PKMN_BREEDER POKEMON_BREEDER")
put("water", "SWIMMER_M SWIMMER_F RS_SWIMMER_M RS_SWIMMER_F TUBER TUBER_M TUBER_F RS_TUBER_M RS_TUBER_F SAILOR RS_SAILOR FISHERMAN RS_FISHERMAN PARASOL_LADY SIS_AND_BRO RS_SIS_AND_BRO")
put("mountain", "HIKER RS_HIKER RUIN_MANIAC RS_RUIN_MANIAC COLLECTOR POKEMANIAC RS_POKEMANIAC")
put("fighter", "BLACK_BELT RS_BLACK_BELT BATTLE_GIRL CRUSH_GIRL CRUSH_KIN EXPERT TRIATHLETE NINJA_BOY")
put("spirit", "HEX_MANIAC CHANNELER")
put("mind", "PSYCHIC RS_PSYCHIC JUGGLER GAMER")
put("sky", "BIRD_KEEPER RS_BIRD_KEEPER BOARDER")
put("science", "SCIENTIST SUPER_NERD ENGINEER INTERVIEWER")
put("street", "BIKER CUE_BALL BURGLAR KINDLER TAMER")
put("rich", "GENTLEMAN RS_GENTLEMAN LADY RS_LADY RICH_BOY BEAUTY RS_BEAUTY OLD_COUPLE PAINTER POKEFAN")
put("school", "YOUNGSTER RS_YOUNGSTER LASS RS_LASS SCHOOL_KID TWINS RS_TWINS SR_AND_JR WINSTRATE YOUNG_COUPLE RS_YOUNG_COUPLE")
put("music", "GUITARIST ROCKER")
put("dragon", "DRAGON_TAMER")
put("ace", "COOLTRAINER COOLTRAINER_2 COOL_TRAINER RS_COOLTRAINER COOL_COUPLE")

-- people met outside a battle too, by the sprite they walk about in
local GFX = {
  BROCK = "g_rock", MISTY = "g_water", LT_SURGE = "g_electric", ERIKA = "g_grass", KOGA = "g_poison", SABRINA = "g_psychic",
  BLAINE = "g_fire", GIOVANNI = "rocket", LORELEI = "e_ice", BRUNO = "e_fighting", AGATHA = "e_ghost", LANCE = "e_dragon",
  ROCKET_M = "rocket", ROCKET_F = "rocket", BLUE = "rival",
  ROXANNE = "g_rock", BRAWLY = "g_fighting", WATTSON = "g_electric", FLANNERY = "g_fire", NORMAN = "g_normal", WINONA = "g_flying",
  TATE = "g_psychic", LIZA = "g_psychic", JUAN = "g_water", SIDNEY = "e_dark", PHOEBE = "e_ghost", GLACIA = "e_ice", DRAKE = "e_dragon",
  STEVEN = "champion", WALLY = "rival", RIVAL_BRENDAN_NORMAL = "rival", RIVAL_MAY_NORMAL = "rival",
  AQUA_MEMBER_M = "aqua", AQUA_MEMBER_F = "aqua", ARCHIE = "aqua", MAGMA_MEMBER_M = "magma", MAGMA_MEMBER_F = "magma", MAXIE = "magma",
}

local TYPES = { [0] = "normal", "fighting", "flying", "poison", "ground", "rock", "bug", "ghost", "steel", nil, "fire", "water",
  "grass", "electric", "psychic", "ice", "dragon", "dark" }
local L = { LOOK = LOOK, CLASS = CLASS, GFX = GFX }
for key, look in pairs(LOOK) do
  look.key = key
  look.live = not look.still
end
function L.of(key) return key and LOOK[key] or nil end
-- (a Gym Leader's, an Elite Four's, from the type most of their Pokémon share)
function L.leader(t) return TYPES[t] and "g_" .. TYPES[t] or "g_normal" end
function L.elite(t) local k = TYPES[t] and "e_" .. TYPES[t] return LOOK[k] and k or "elite" end
return L
