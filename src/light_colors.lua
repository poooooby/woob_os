-- The PC's light strips' colours (Settings > Display > Light Strip): the pad's blue (Default), one colour
-- (Single Colour) or a theme of several flowing along them (Multicolour). Data only; desktop.lua draws them.
--
--   Lc.MODES / Lc.COLORS / Lc.THEMES: the choices, in order (ids) ; Lc.MODE_WORDS / COLOR_WORDS / THEME_WORDS:
--   each one's words key ; Lc.palette(mode, color, theme) -> nil (Default) | a kept list of colours (0..255),
--   one for a single colour ; Lc.speed(theme) -> how fast a theme flows (colours a second at rest)

local Lc = {}

Lc.MODES = { "default", "single", "multi" }
Lc.MODE_WORDS = { default = "settings.lightDefault", single = "settings.lightSingle", multi = "settings.lightMulti" }

-- (the rainbow's colours, then pink and white: bright enough to glow on the body's dark aluminium)
local COLOR = {
  red = { 255, 64, 64 }, orange = { 255, 150, 40 }, yellow = { 255, 226, 60 }, green = { 70, 230, 110 },
  blue = { 70, 140, 255 }, indigo = { 110, 96, 255 }, violet = { 190, 90, 255 }, pink = { 255, 110, 190 },
  white = { 240, 244, 255 },
}
Lc.COLORS = { "red", "orange", "yellow", "green", "blue", "indigo", "violet", "pink", "white" }
Lc.COLOR_WORDS = {}
for _, id in ipairs(Lc.COLORS) do Lc.COLOR_WORDS[id] = "settings.light." .. id end

-- (each theme's colours run along the strip in this order and round again; speed: colours a second)
local THEME = {
  rainbow = { speed = 0.9, { 255, 50, 50 }, { 255, 150, 30 }, { 255, 235, 50 }, { 60, 230, 90 }, { 40, 200, 255 },
              { 70, 90, 255 }, { 180, 70, 255 } },
  pastel = { speed = 0.35, { 255, 170, 190 }, { 255, 210, 160 }, { 255, 245, 170 }, { 170, 240, 200 },
             { 160, 210, 255 }, { 210, 180, 255 } },
  spring = { speed = 0.35, { 140, 235, 120 }, { 255, 190, 215 }, { 255, 240, 140 }, { 190, 240, 255 } },
  summer = { speed = 0.45, { 255, 210, 50 }, { 255, 120, 60 }, { 40, 220, 230 }, { 255, 90, 150 } },
  fall = { speed = 0.3, { 230, 90, 30 }, { 255, 170, 40 }, { 200, 60, 40 }, { 240, 200, 90 } },
  winter = { speed = 0.3, { 230, 245, 255 }, { 140, 200, 255 }, { 90, 130, 255 }, { 190, 225, 255 } },
  aurora = { speed = 0.25, { 60, 255, 160 }, { 40, 220, 210 }, { 110, 120, 255 }, { 200, 90, 255 },
             { 70, 240, 140 } },
  ocean = { speed = 0.3, { 30, 120, 255 }, { 40, 210, 240 }, { 120, 250, 230 }, { 50, 160, 255 } },
  sunset = { speed = 0.3, { 255, 200, 70 }, { 255, 120, 70 }, { 255, 70, 120 }, { 160, 80, 220 } },
  neon = { speed = 0.8, { 255, 40, 200 }, { 40, 240, 255 }, { 190, 255, 40 }, { 140, 60, 255 } },
  fire = { speed = 0.7, { 255, 60, 20 }, { 255, 150, 30 }, { 255, 225, 80 }, { 255, 100, 30 } },
  pokeball = { speed = 0.4, { 255, 50, 50 }, { 255, 50, 50 }, { 245, 245, 250 }, { 245, 245, 250 } },
}
Lc.THEMES = { "rainbow", "pastel", "spring", "summer", "fall", "winter", "aurora", "ocean", "sunset", "neon", "fire",
              "pokeball" }
Lc.THEME_WORDS = {}
for _, id in ipairs(Lc.THEMES) do Lc.THEME_WORDS[id] = "settings.lightTheme." .. id end

-- (a single colour's palette: a list of one, kept)
local ONE = {}
for id, c in pairs(COLOR) do ONE[id] = { c } end

function Lc.palette(mode, color, theme)
  if mode == "single" then return ONE[color] or ONE.blue end
  if mode == "multi" then return THEME[theme] or THEME.rainbow end
  return nil
end

function Lc.speed(pal) return pal and pal.speed or 0.3 end

return Lc
