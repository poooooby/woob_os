-- Whose words some of HeartGold / SoulSilver's messages are (src/gen4/dialogue.lua): the cart writes "Professor Elm: "
-- before most of what the story's people say, but not before all of it, and never before Mom's or Mr. Pokémon's. These go by
-- the message's bank and number, read beside the scripts that say them; the same in both games.
--
--   PEOPLE[key] = { look = its key in src/dialogue_looks.lua | nil (the plain box),
--                   at = { bank, number } -- a message that begins with the name, whatever language it's shown in
--                   | word = a word's key | player = the field of the player's record the name is kept in }
--   SAID[bank][number] = a key of PEOPLE | false (somebody nobody names, though a named one talks in the same script)

local PEOPLE = {
  mom = { at = { 40, 41 } }, elm = { at = { 543, 5 } }, oak = { at = { 451, 26 } }, mrPokemon = { word = "dialogue.mrPokemon" },
  kurt = { at = { 571, 3 } }, bill = { at = { 586, 3 } }, baoba = { at = { 396, 4 } }, eusine = { at = { 399, 7 } }, zuki = { at = { 58, 0 } },
  clair = { look = "g_dragon", at = { 129, 1 } }, lance = { look = "champion", at = { 626, 5 } }, steven = { look = "champion", at = { 483, 17 } },
  giovanni = { look = "rocket", at = { 131, 4 } }, friend = { player = "friendName" }, rival = { look = "rival", player = "rivalName" },
}
local ROWS = {
  [58] = { zuki = "2-3" }, [61] = { eusine = "1" }, [111] = { lance = "5-7" }, [113] = { lance = "10-13" }, [115] = { friend = "62-67" },
  [125] = { zuki = "2-3" }, [128] = { rival = "0-1" }, [129] = { clair = "0 3-5" }, [130] = { clair = "10-12 14-15 17" },
  [131] = { giovanni = "0-1 3", friend = "11-14 17-19 22-23 26-27" }, [255] = { oak = "13" },
  [360] = { rival = "6", friend = "15-20 23-24", giovanni = "8-10" }, [373] = { friend = "2-4" },
  [377] = { mrPokemon = "0-7 16-17 19-23 26-27", oak = "13-14" }, [379] = { friend = "4-7" }, [384] = { friend = "39-40 44-45" },
  [396] = { baoba = "6-7" }, [399] = { eusine = "8-9" }, [451] = { oak = "3-5 43-47 51 57", [false] = "32" }, [460] = { steven = "8-9" },
  [483] = { eusine = "15", steven = "16 19-22" }, [527] = { lance = "2-3" }, [542] = { elm = "18" },
  [543] = { elm = "38-39 47-48 62-66 76-79 81-82 86-90 100-101 104-105" }, [545] = { mom = "0-7 9-28 33-34" }, [550] = { rival = "13-15" },
  [571] = { kurt = "0", [false] = "15 17-19" }, [572] = { eusine = "16" }, [586] = { bill = "4-5" }, [604] = { rival = "0" },
  [615] = { bill = "1" }, [626] = { lance = "2-4 7" },
}
local SAID = {}
for bank, who in pairs(ROWS) do
  SAID[bank] = {}
  for key, list in pairs(who) do
    for a, b in list:gmatch("(%d+)%-?(%d*)") do
      for n = tonumber(a), tonumber(b) or tonumber(a) do SAID[bank][n] = key end
    end
  end
end
return { PEOPLE = PEOPLE, SAID = SAID }
