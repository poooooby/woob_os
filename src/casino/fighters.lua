-- Live Fights' data: every fighter's base stats and types (the Gen 3 games' own numbers, the same on every
-- game so a bout plays alike everywhere), the type chart those games use, each type's colour. The sprites
-- are assets/pmd/<dex>.png (src/pmd_data.lua): a fighter needs both.
--
--   F = fighters ; F.STATS[dex] = { hp, atk, def, spa, spd, spe, type1, type2 | nil }
--   F.eff(attacking, defending) -> 0 | 0.5 | 1 | 2 ; F.against(type, t1, t2) -> both multiplied
--   F.COLOR[type] = { r, g, b } ; types are the game's numbers (lang "type.<n>"): 0 Normal, 1 Fighting,
--   2 Flying, 3 Poison, 4 Ground, 5 Rock, 6 Bug, 7 Ghost, 8 Steel, 10 Fire, 11 Water, 12 Grass, 13 Electric,
--   14 Psychic, 15 Ice, 16 Dragon, 17 Dark

local NOR, FIG, FLY, POI, GRO, ROC, BUG, GHO, STE = 0, 1, 2, 3, 4, 5, 6, 7, 8
local FIR, WAT, GRA, ELE, PSY, ICE, DRA, DAR = 10, 11, 12, 13, 14, 15, 16, 17

local STATS = {
  [3] = { 80, 82, 83, 100, 100, 80, GRA, POI }, [6] = { 78, 84, 78, 109, 85, 100, FIR, FLY },
  [9] = { 79, 83, 100, 85, 105, 78, WAT }, [25] = { 35, 55, 30, 50, 40, 90, ELE }, [26] = { 60, 90, 55, 90, 80, 100, ELE },
  [34] = { 81, 92, 77, 85, 75, 85, POI, GRO }, [39] = { 115, 45, 20, 45, 25, 20, NOR }, [52] = { 40, 45, 35, 40, 40, 90, NOR },
  [54] = { 50, 52, 48, 65, 50, 55, WAT }, [57] = { 65, 105, 60, 60, 70, 95, FIG }, [59] = { 90, 110, 80, 100, 80, 95, FIR },
  [62] = { 90, 85, 95, 70, 90, 70, WAT, FIG }, [65] = { 55, 50, 45, 135, 85, 120, PSY }, [68] = { 90, 130, 80, 65, 85, 55, FIG },
  [76] = { 80, 110, 130, 55, 65, 45, ROC, GRO }, [80] = { 95, 75, 110, 100, 80, 30, WAT, PSY },
  [94] = { 60, 65, 60, 130, 75, 110, GHO, POI }, [95] = { 35, 45, 160, 30, 45, 70, ROC, GRO },
  [106] = { 50, 120, 53, 35, 110, 87, FIG }, [107] = { 50, 105, 79, 35, 110, 76, FIG }, [108] = { 90, 55, 75, 60, 75, 30, NOR },
  [112] = { 105, 130, 120, 45, 45, 40, GRO, ROC }, [115] = { 105, 95, 80, 40, 80, 90, NOR },
  [123] = { 70, 110, 80, 55, 80, 105, BUG, FLY }, [125] = { 65, 83, 57, 95, 85, 105, ELE }, [126] = { 65, 95, 57, 100, 85, 93, FIR },
  [127] = { 65, 125, 100, 55, 70, 85, BUG }, [128] = { 75, 100, 95, 40, 70, 110, NOR }, [129] = { 20, 10, 55, 15, 20, 80, WAT },
  [130] = { 95, 125, 79, 60, 100, 81, WAT, FLY }, [131] = { 130, 85, 80, 85, 95, 60, WAT, ICE },
  [143] = { 160, 110, 65, 65, 110, 30, NOR }, [149] = { 91, 134, 95, 100, 100, 80, DRA, FLY },
  [154] = { 80, 82, 100, 83, 100, 80, GRA }, [157] = { 78, 84, 78, 109, 85, 100, FIR }, [160] = { 85, 105, 100, 79, 83, 78, WAT },
  [181] = { 90, 75, 75, 115, 90, 55, ELE }, [185] = { 70, 100, 115, 30, 65, 30, ROC }, [197] = { 95, 65, 110, 60, 130, 65, DAR },
  [202] = { 190, 33, 58, 33, 58, 33, PSY }, [208] = { 75, 85, 200, 55, 65, 30, STE, GRO }, [212] = { 70, 130, 100, 55, 80, 65, BUG, STE },
  [214] = { 80, 125, 75, 40, 95, 85, BUG, FIG }, [217] = { 90, 130, 75, 75, 75, 55, NOR }, [229] = { 75, 90, 50, 110, 80, 95, DAR, FIR },
  [237] = { 50, 95, 95, 35, 110, 70, FIG }, [241] = { 95, 80, 105, 40, 70, 100, NOR }, [248] = { 100, 134, 110, 95, 100, 61, ROC, DAR },
  [254] = { 70, 85, 65, 105, 85, 120, GRA }, [257] = { 80, 120, 70, 110, 70, 80, FIR, FIG },
  [260] = { 100, 110, 90, 85, 90, 60, WAT, GRO }, [272] = { 80, 70, 70, 90, 100, 70, WAT, GRA },
  [286] = { 60, 130, 80, 60, 60, 70, GRA, FIG }, [288] = { 80, 80, 80, 55, 55, 90, NOR }, [289] = { 150, 160, 100, 95, 65, 100, NOR },
  [296] = { 72, 60, 30, 20, 30, 25, FIG }, [297] = { 144, 120, 60, 40, 60, 50, FIG }, [302] = { 50, 75, 75, 65, 65, 50, DAR, GHO },
  [303] = { 50, 85, 85, 55, 55, 50, STE }, [306] = { 70, 110, 180, 60, 60, 50, STE, ROC }, [308] = { 60, 60, 75, 60, 75, 80, FIG, PSY },
  [335] = { 73, 115, 60, 60, 60, 90, NOR }, [336] = { 73, 100, 60, 100, 60, 65, POI }, [373] = { 95, 135, 80, 110, 80, 100, DRA, FLY },
  [376] = { 80, 135, 130, 95, 90, 70, STE, PSY },
}

-- the chart: what an attacking type does to a defending one where it isn't 1 (2 strong, 0.5 weak, 0 nothing)
local CHART = {
  [NOR] = { [ROC] = 0.5, [GHO] = 0, [STE] = 0.5 },
  [FIG] = { [NOR] = 2, [FLY] = 0.5, [POI] = 0.5, [ROC] = 2, [BUG] = 0.5, [GHO] = 0, [STE] = 2, [PSY] = 0.5, [ICE] = 2, [DAR] = 2 },
  [FLY] = { [FIG] = 2, [ROC] = 0.5, [BUG] = 2, [STE] = 0.5, [GRA] = 2, [ELE] = 0.5 },
  [POI] = { [POI] = 0.5, [GRO] = 0.5, [ROC] = 0.5, [GHO] = 0.5, [STE] = 0, [GRA] = 2 },
  [GRO] = { [FLY] = 0, [POI] = 2, [ROC] = 2, [BUG] = 0.5, [STE] = 2, [FIR] = 2, [GRA] = 0.5, [ELE] = 2 },
  [ROC] = { [FIG] = 0.5, [FLY] = 2, [GRO] = 0.5, [BUG] = 2, [STE] = 0.5, [FIR] = 2, [ICE] = 2 },
  [BUG] = { [FIG] = 0.5, [FLY] = 0.5, [POI] = 0.5, [GHO] = 0.5, [STE] = 0.5, [FIR] = 0.5, [GRA] = 2, [PSY] = 2, [DAR] = 2 },
  [GHO] = { [NOR] = 0, [GHO] = 2, [STE] = 0.5, [PSY] = 2, [DAR] = 0.5 },
  [STE] = { [ROC] = 2, [STE] = 0.5, [FIR] = 0.5, [WAT] = 0.5, [ELE] = 0.5, [ICE] = 2 },
  [FIR] = { [ROC] = 0.5, [BUG] = 2, [STE] = 2, [FIR] = 0.5, [WAT] = 0.5, [GRA] = 2, [ICE] = 2, [DRA] = 0.5 },
  [WAT] = { [GRO] = 2, [ROC] = 2, [FIR] = 2, [WAT] = 0.5, [GRA] = 0.5, [DRA] = 0.5 },
  [GRA] = { [FLY] = 0.5, [POI] = 0.5, [GRO] = 2, [ROC] = 2, [BUG] = 0.5, [STE] = 0.5, [FIR] = 0.5, [WAT] = 2, [GRA] = 0.5, [DRA] = 0.5 },
  [ELE] = { [FLY] = 2, [GRO] = 0, [WAT] = 2, [GRA] = 0.5, [ELE] = 0.5, [DRA] = 0.5 },
  [PSY] = { [FIG] = 2, [POI] = 2, [STE] = 0.5, [PSY] = 0.5, [DAR] = 0 },
  [ICE] = { [FLY] = 2, [GRO] = 2, [STE] = 0.5, [FIR] = 0.5, [WAT] = 0.5, [GRA] = 2, [ICE] = 0.5, [DRA] = 2 },
  [DRA] = { [STE] = 0.5, [DRA] = 2 },
  [DAR] = { [FIG] = 0.5, [GHO] = 2, [STE] = 0.5, [PSY] = 2, [DAR] = 0.5 },
}
local COLOR = {
  [NOR] = { 168, 168, 120 }, [FIG] = { 192, 48, 40 }, [FLY] = { 136, 152, 240 }, [POI] = { 160, 64, 160 },
  [GRO] = { 216, 176, 96 }, [ROC] = { 176, 152, 72 }, [BUG] = { 160, 176, 32 }, [GHO] = { 104, 88, 152 },
  [STE] = { 168, 168, 200 }, [FIR] = { 240, 112, 48 }, [WAT] = { 96, 136, 240 }, [GRA] = { 112, 192, 80 },
  [ELE] = { 240, 200, 48 }, [PSY] = { 240, 88, 136 }, [ICE] = { 144, 208, 216 }, [DRA] = { 112, 80, 240 },
  [DAR] = { 112, 88, 72 },
}

local F = { STATS = STATS, CHART = CHART, COLOR = COLOR }
function F.eff(atk, def)
  local row = CHART[atk]
  local m = row and row[def]
  if m == nil then return 1 end
  return m
end
function F.against(atk, t1, t2)
  local m = F.eff(atk, t1)
  if t2 and t2 ~= t1 then m = m * F.eff(atk, t2) end
  return m
end
return F
