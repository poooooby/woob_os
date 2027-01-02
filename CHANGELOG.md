# Changelog

All notable changes to this mod are documented here, in
[keep a changelog](https://keepachangelog.com/en/1.1.0/) format.

## [Unreleased]

### Added
- **HeartGold, SoulSilver, Black and White on a handheld with two built-in screens:** the lower one is WoobOS's. The START
  menu is there as big keys, with SAVE on a page of it, and names are typed on WoobOS's keyboard. By touch or with the
  buttons. HeartGold and SoulSilver have the menu there all the time, as their own is; on Black and White the C-Gear stays,
  and a tap on it or START opens the menu. An option, Lower Screen, on by default. Battles, questions, contests and the
  Safari Zone keep the game's own lower screen, and with Kanto Gear nothing changes.
- **Dialogue: trades tell you what you're getting.** The Berry Powder man, the Game Corner's prizes and coins, the
  vending machines and the other people who sell or swap without a shop now show each thing's picture, its price, what it
  does and how many are in your Bag, with what you have to spend above the list. Prices you can't pay are faded. FireRed,
  LeafGreen, Ruby, Sapphire and Emerald. On a phone held upright the list keeps to the right, so the place stays in view.
- **Dialogue: long lists by touch.** Drag the list or tap its arrows, and leave with the cross. A touch on something for
  sale shows what it is, a second one takes it. With the touch pad off, the last rows and Exit couldn't be reached.

- **Battle UI and Touch Battle: what each move is, on its button.** A small mark for its class (a burst is physical, rings
  are special, a turning disc is status), its power and its accuracy, on all fifteen games. The class is the one the battle
  goes by: the move's own on the DS games and with WoobleDex's Move Split, its type's on the older ones. The match-up has
  moved up beside the move's name.

### Changed
- **One look for what's chosen:** the row you're on is a filled key with white words on every screen: the Bag, Party, Boxes,
  Items, Mart, Mail, R-Bay, GTS, Phone, Pokédex, Settings and the rest. With a menu open over it, or on the other side of
  the screen, it stays marked, paler, with a bar at both ends.
- **The Bag on a phone held upright:** an item's menu opens under its row, no longer on top of it. In the Boxes the Pokémon
  you touched is marked while its menu is open.
- **WoobPad stays when the Desktop option is off.** That option is for the PC only now, with the 3D Town Map and the
  Pokédex; WoobPad, its banners, WoobOS's phone calls and the daily swarm go by WoobPad's own option. If you play with the
  Desktop off and WoobPad on, you'll see WoobPad again.
- **Legendary and Mythical Pokémon on R-Bay and the GTS come at the level they're met at,** in every game: Mewtwo from
  Lv. 70, Articuno, Zapdos and Moltres from 50, and the others from theirs. The ones only events gave away are the event's
  own, with its trainer's name and ID, so they obey by your Badges, and most of them are never shiny: on Emerald, Mew is
  Aura's and Jirachi WISHMKR's, on HeartGold, Arceus is TRU's (Lv. 100). On Black and White the older ones have come over
  with the Poké Transfer.
- **Names in normal spelling:** items, moves, abilities, natures, Pokémon and their descriptions are written "Hyper
  Potion", not "HYPER POTION", on Ruby, Sapphire, Emerald, FireRed and LeafGreen too. Nicknames stay as you typed them.
- **A Pokémon's name on its big card** is in the lettering of the titles and the battle buttons, outlined in the card's own
  colour: in the Party, Pokémon Info, the Pokédex, the Hall of Fame, the Ribbons and the GTS. Lists keep their bold names.
- **One look for money in every theme:** the same Pokédollar sign everywhere, and prices in the colour of the words
  beside them.
- **HeartGold and SoulSilver themes:** the dialogue boxes, their answers and lists have the gold or steel frame of the
  rest of the theme.
- **Retro themes: numbers are easy to read.** Their pixel font is now Galmuri11. In the old one, Pixelify Sans, a 2 looked
  like an 8, an E like a 3 and a 5 like an S. If you were using Pixelify Sans, you have Galmuri11 now. It writes Japanese
  too, and has a Pokédollar sign of its own.

### Fixed
- **Pokémon from WoobOS hold up in a cartridge save.** Most from R-Bay, the Casino's prizes and the GTS were refused by
  PKHeX after exporting a .sav: met at a level and a place where there are none. Now each has a real origin, hatched, met
  or an event's, legendary, mythical and shiny ones included, in all fifteen games. New ones only: those you have, and bids
  already running, stay as they are.
- **A level from a Rare Candy no longer gets lost in the Boxes.** Using one in WoobOS's Party or Bag didn't raise the
  Pokémon's EXP, so in a box, or in an exported .sav, it was a level lower. Those in your Boxes are put right when you open
  them.
- **A .sav leaves WoobOS's own things behind, and now the pages say so.** A line at the bottom of the Bank and the GTS tells
  you to take your money and your Pokémon back before you export a cartridge save.
- **HeartGold and SoulSilver: Pokémon from newer games have their own small icon.** With WoobleDex and WoobleSpritePack, a
  Sprigatito showed a Bulbasaur in the START menu, the Party, the Boxes and the other lists.
- **HeartGold and SoulSilver: the START menu and the title screen name the right place.** In New Bark Town they said
  Fullmoon Island.

## [2.0.4] - 2027-01-01

### Changed
- **Dialogue and Prof. Oak's speech:** when the text moves on, the line that stays slides up the box.
- HeartGold and SoulSilver, with Kanto Gear: the touch START menu shows on both screens, with the same button chosen on
  each.

### Fixed
- **Double battles on a phone held on its side:** with Battle UI on, choosing a move brings up whom it's for, as it does
  upright. FireRed, LeafGreen, Ruby, Sapphire and Emerald kept showing the moves and took no taps there. Tap a name or
  the Pokémon's own box. HeartGold, SoulSilver, Black and White have the same page, with three a side in a triple battle.
- HeartGold and SoulSilver, with Battle UI or Touch Battle on: a tap on the scenery no longer picks a command, a move or
  a target.
- "Show Touch Pad" no longer comes up over Battle UI's keys.
- **HeartGold and SoulSilver: a line is no longer typed twice.** When the text moved on, the second line went up and was
  typed out again from its first letter. It did so in Prof. Oak's speech, and in the field with Dialogue on.
- **HeartGold and SoulSilver: your mom has a box with her name.** Her words looked like a message from the game. Mr.
  Pokémon has his too, and Prof. Elm, Prof. Oak, Lyra, Ethan, Eusine, Steven, Lance and your rival keep theirs all through
  a scene. Kurt's granddaughter is no longer called Kurt.
- **Naming your character with Kanto Gear:** its keyboard and WoobOS's are one. The letters, the page and the chosen key
  are the same on both screens, whichever one you type on.
- **START with Kanto Gear on HeartGold and SoulSilver:** the buttons move the menu on both screens, and a touch on the
  lower one opens what you touched.
- With Kanto Gear in the same window as the game, the touch START menu, its SAVE page, the title menu and a new game's
  opening no longer end up behind it.

## [2.0.3] - 2027-01-01

### Changed
- **Title Menu is on by default**, on every game: the menu after the title screen, and a new game's opening with it. Until
  now it was first offered once you were out in the field, past both. If you've turned it off, or turned it down when
  WoobOS asked about the new look, it stays off. The switch is under Modern UI in WoobOS's options.

### Fixed
- **HeartGold, SoulSilver, Black and White: Build Your WoobOS**, the page that asks which parts of the new look you'd
  like, comes up there too, the first time you're out in the field. It asks once for the whole install: an answer given
  in any game counts for all of them.
- Red, Blue, Yellow, Gold, Silver and Crystal: with OmniUI on, its title menu and opening stay, as on the other games.
- Ruby, Sapphire and Emerald: a mod's option changed in the title menu's Options is kept after you close the game.

## [2.0.2] - 2026-12-31

### Fixed
- **A Back key in landscape battles.** With Battle UI on and the phone on its side, there was no way back from the moves
  by touch in HeartGold, SoulSilver, Black and White: only the upright touch panel had a Back key. Now it's beside the
  moves too, and while choosing a target.
- The other games show the same key when there's no B on the screen, as with the Touch Pad turned off.

## [2.0.1] - 2026-12-31

### Fixed
- **iPhone: the map is the right way up.** In the Map app, the Town Map and the Fly map the land was upside down under
  its pins, so a town's name stood over the wrong place. In HeartGold, SoulSilver, Black and White the flat map was too.
- iPhone: a portrait from a sprite mod no longer goes blank in the Phone or in the professor's window after the screen
  turns.

## [2.0.0] - 2026-12-31

A new look for every screen, battles, dialogue and the title included; the DS games, in beta; four themes after
them; and buttons made for a thumb.

### Added
- **HeartGold and SoulSilver, in beta.** The engine's support for them is still being built and so is ours: things
  are missing, and updates to either can break something until the other catches up. What's here: the Pokémon Center's PC as the WoobOS desktop and WoobPad in the START
  menu, with the themes, wallpapers, languages and Settings, on one screen or two. The apps are here too: Boxes
  (with the game's wallpapers), Mail, the Mart, the Bank, R-Bay, GTS, the Casino, Errands, Challenges, the News, the Hall
  of Fame, the Pokédex (Johto and National, moves, evolutions, forms, and where to find each one by the time of day, the
  rods, Rock Smash and Headbutt), the Phone and the Radio. START's Pokédex is WoobOS's, the game's own a button away.
  The Photo Album shows Cameron's photos as prints on a board, each one's scene alive when you open it. Ball
  Capsules are decorated by dragging Seals onto them, and tried out on the spot; the Pokégear is an app on WoobPad.
  And the 3D map: Johto and Kanto from the game's own land, buildings and light, by day and by night, in the Map app, for
  Fly and for the Pokémon Center's wall map.
  Between the towns and routes lies open country: coasts, lakes, hills, woods and mountains in the game's own colours.
  And the modern Pokémon menu, summary and Bag, in battles too (each Ball's chance, how each Pokémon fares): field moves, items, TMs, evolution stones, held items
  and letters, all eight pockets, and Pokémon, moves and items from other mods.
  And the real shops, every counter with its own goods, and selling from the Bag. And the trainer card,
  with the game's own a button away for signing it. And OPTIONS, with Controls and every mod's options.
  And Battle UI (off unless you turn it on): the Pokémon stay in sight while you choose, on one screen.
  And Dialogue (off unless you turn it on): what people say, signs, questions and lists, with Gym Leaders, the Elite
  Four, the Champion, your rival and Team Rocket in looks of their own.
  And Title Menu (off unless you turn it on): Continue with your trainer, party and Badges over Ho-Oh or Lugia's sky,
  and a new game's opening: Professor Oak and Marill, boy or girl, and your name on WoobOS's keyboard.
  And evolutions, a first catch's Pokédex page and nicknames, full screen.
  And the GPS: a waypoint's way over Johto and Kanto on the 3D map, with what's in the way signed, and the Overworld GPS
  arrow. And Map Objectives: each place's story moments, Gyms, key items, people and shops, ticked as you go.
  And the Pokémon Center's monitor. And the touch START menu and save screen, with the Running Shoes and registered items on it.
  And Touch Battle (off unless you turn it on): a battle's commands as big buttons on a phone held upright.
- **Black and White, in beta.** The Pokémon Center's PC as the WoobOS desktop, and WoobPad on SELECT (or the
  Pad button) in the field menu, with the themes, wallpapers, languages and Settings, on one screen or two. And the apps:
  Boxes with the Battle Box and its summary, Mail, the Mart, the Bank, the GTS, R-Bay, Errands, Challenges, the News, the Casino, the Hall of
  Fame (the team that first finished the story too), Professor Juniper's rating, Help and the Pokédex, with Unova's numbers, hidden abilities, and where each Pokémon is by the season. And the modern
  Pokémon menu, summary and Bag, with letters, the Ready list, selling, and the choices the game's people ask for; in
  battles too, triple and rotation battles among them, with each Ball's chance. And the Battle UI (off unless you turn it
  on), up to six boxes of it (small and see-through in triple and rotation battles, so nobody's hidden), and Touch Battle for a phone held upright. And the shops at our counter, the Trainer Card with Unova's
  Badges, OPTIONS, the Pokémon Center's monitor, evolutions, and a page for every catch, with a nickname. And the
  Dialogue Boxes (off unless you turn it on), with looks for Unova's leaders, Elite Four, N and Team Plasma. And the title
  menu and Professor Juniper's introduction (off unless you turn it on). And Touch START, with SAVE on a page of its own
  (off unless you turn it on). And Unova's 3D map, by the season and the hour, for the Town Map and Fly too, with the GPS
  and its arrow in the field, the story's roadblocks signed, and Map Objectives for every place.
- **Four themes after the DS games:** HeartGold, SoulSilver, Unova White and Unova Black, on every game, under Theme (the
  option, Settings > Display > Appearance, or the setup page).
  - **HeartGold** (light) and **SoulSilver** (dark) are all curves: a big Poké Ball and waves behind every screen, the
    same on both sides, on porcelain with gold lines or deep colours with silver ones, a touch of the screen's own colour
    in it, broad round frames on ivory or deep sea blue, a red ring round what's chosen, buttons, tabs and titles
    with small, neat corners. The touch controls lie on a battle court, porcelain with gold lines or slate with silver:
    FIGHT's foot arches over BAG, RUN and POKéMON along the court's own wave, the moves are drawn in a little at the
    waist, and the touch START menu's keys are in quiet, warm (HeartGold) or cool (SoulSilver) colours.
  - **Unova White** and **Unova Black** are all angles: corners cut off, keys with pointed ends, fine lit lines, and a
    grid with lights running along it.
  - **Battles have an edge to them** with Battle UI on. In HeartGold and SoulSilver each health box sweeps out toward its
    Pokémon in a curved blade with two feathers behind it; in the Unova pair its end is a lightning bolt with shards broken
    off it. Both take a little of the Pokémon's type, and burns, frost, low HP and Dynamax follow the same outline. Names,
    levels and HP are in dark letters on the pale themes' boxes, Light's and Retro's too.
  - **Message boxes, questions, menus over a page and notifications** follow the keys' shape: small corners, drawn in a
    little at the waist, in HeartGold and SoulSilver. The frame round FIGHT, BAG, POKéMON and RUN and the keys in it are
    cut from one curve.
  - Each has a PC and a WoobPad of its own, and dresses the menus, battles, dialogue, touch keys and title too. The
    first two bring the Nunito typeface, the other two Lexend, unless you've picked one yourself.
- **WoobleDex's Bigger PC on the DS games:** all 42 Boxes on HeartGold and SoulSilver, 40 on Black and White, in Boxes on
  the PC and WoobPad.
- **WoobleDex's Mega Evolution, Z-Moves, Ultra Burst and Terastallization on the DS games:** a button beside the moves in
  Battle UI (R, and L for the next one) and on Touch Battle's panel, with the moves renamed as they'll be. The health box
  wears the change, with its new types, and the panel stays up under a cut-in: tap it to skip.
  Galar Rising's Dynamax is there too, with or without WoobleDex: the button, the Max Moves by name, and the health box's
  storm.
- **The Pokédex on the DS games** calls WoobleDex's forms by their names (Alolan, Galarian, Hisuian), each with its own
  height and weight, and with its Register Owned on,
  counts what's in your party and Boxes as caught when it opens.
- **R-Bay** sells Unova's legendary and mythical Pokémon as legends and myths.
- **Kanto Gear on more games.** R//OCKET.EXE, R-Bay and the GTS are in its Silph Store on Red, Blue, Yellow, Gold, Silver,
  Crystal, HeartGold, SoulSilver, Black and White too, on the Gear's own screen. And a battle's Bag, Pokémon menu and summary open there
  on all of them (Kanto Gear Battle Menus), with the battle left on the game's screen. Touch Battle stands aside for it on
  the DS games, as on the GBA games.
- **Touch Battle** (FireRed, LeafGreen, Ruby, Sapphire, Emerald; off unless you turn it on): on a phone held upright, a
  battle's commands as big buttons in the empty space under the picture, after HeartGold and SoulSilver. FIGHT with your
  Pokémon on it, the Bag, Pokémon and Run; your moves in their types' colours with their PP; whom to aim at in a double
  battle; Yes and No; a Safari battle's own commands. Tap anywhere to go on through the words. The game's box keeps its
  words, both teams' Poké Balls show who's left, and a controller works on it too. In every theme and language, with
  WoobleView or without. Under Modern UI in WoobOS's options and in Settings > Features; not offered with Kanto Gear.
  WoobleDex's Mega Evolution, Z-Power, Ultra Burst and Terastallization and Galar Rising's Dynamax get a button by BACK,
  with one more to switch between them; hold a move to put it in another's place; HP shows the numbers in a double
  battle. The panel stays up through their scenes, and a tap skips one. With OmniUI on, the buttons come up under its
  console.
- **Type Matchup**, under it: how well each move does, on its button. Detailed (4×, 2×, 1×, 0.5×, 0.25×, 0×), Limited
  (Super effective, Not very effective, No effect, for species you've battled before or caught) or Off.
- **Last Ball** (every game): in a wild battle, SELECT on the commands throws the last Ball you threw again, without
  opening the Bag. A button beside the commands does the same by touch, and shows how many you have and the chance to
  catch. Before you've thrown one, or when you're out of them, it's the first in the Bag; never the Master Ball. By the
  game's own menu, in Battle UI and on Touch Battle's panel. Under Modern UI in WoobOS's options and in Settings >
  Features.
- **Touch START Menu** (FireRed, LeafGreen, Ruby, Sapphire, Emerald; off unless you turn it on): START as big keys in
  Touch Battle's look, at the foot of an upright screen where your thumbs are, or down the side of a wide one. PARTY
  carries your Pokémon with their HP and any condition (poisoned, asleep and so on); everything else on the game's menu has a key, other mods' entries too. Hold a key to
  move it somewhere else (SELECT with a controller): your order is kept. With more than three rows the next one peeks out,
  with an arrow to tap, and the menu's edge has a grip to swipe it away by. Swipe the menu down or tap the field to put it
  away. SAVE is a page of the same menu: who's playing, your party, Badges, Pokédex and play time, with big answers,
  and it says how the save went. The on-screen buttons stand aside while it's open. Under Modern UI in WoobOS's options and in Settings >
  Features. With OmniUI drawing the menu, OmniUI's stays.
- **Dialogue Boxes** (FireRed, LeafGreen, Ruby, Sapphire, Emerald; off unless you turn it on): what people say, signs,
  Yes and No, lists of answers and the money, Coins, Berry Powder and lift windows, in WoobOS's themes. Trainers have a
  look of their own: Gym Leaders by their type, the Elite Four, the Champion, rivals, Frontier Brains and Teams Rocket,
  Aqua and Magma with moving scenes (water, flames, grass, boulders and more), everybody else a still one, with their
  name on a plate, kept through a long scene's item and system messages. Tap an answer to pick it, or the box to go on. Battles have Battle UI.
- **Title Menu** (every game; off unless you turn it on): the menu after the title screen, full screen over a moving
  scene of each game's own. Continue comes first, on a card with your trainer, where they are, money, play time, Pokédex,
  badges and party, under the game's own logo (Red, Blue and Yellow have their name in words); New Game asks before a save is started over. A new game's opening is made over with it: the professor
  on stage, a Pokémon out of its ball, the boy and the girl side by side, names typed on WoobOS's keyboard, Gold /
  Silver / Crystal's clock under a sky by the hour, FireRed / LeafGreen's pages on the controls and the world. By touch
  or controller, upright or wide, in every theme and language. Under Modern UI. OmniUI's title menu stays while it's on.
- **A notice for the new look** (every game): the first time you're out in the field, a page in the same look asks once
  which parts of it you'd like: the theme, tried on the page as you go through them, Modern Menus, Battle UI, Dialogue Boxes and Title Menu, and the touch ones when you play
  by touch. Each has a switch and a small moving preview, with your own party in it. Install puts your choices on, one
  tick at a time, and takes you back to the game; Not now leaves everything as it was. It also says not to run WoobOS
  together with other UI mods.
- **The PC's boot made over**: the W is folded stroke by stroke over a glow in your game's colour, with a light running
  along it, the name, a glossy bar and the version in the corner. Blocks and big dots in the Retro themes. Once the bar is
  full it says "Welcome" and your name; WoobPad does too, the first time you take it out after loading a save.
- **WoobOS and its version** in the corner of the title menu.
- **Battle UI** (every game; off unless you turn it on): a battle's HP boxes, words, commands, moves and Yes / No in
  WoobOS's themes. The boxes react: a burn burns, a freeze ices over, poison drips,
  paralysis crackles, sleep drifts, low HP pulses red, and each hit lands with its type's effect, its damage and how
  effective it was. Healing lights the box and says how much came back, a
  cured condition has its own way out (ice cracks off, a burn goes out in smoke, the Zs pop, poison and paralysis rinse
  away), level ups shine gold, and stat changes are tags beside it.
  A level up shows the level on a gold plate over its stats, each in its own colour and counting up. WoobleDex's Mega Evolution,
  Terastallization and Z-Power and Galar Rising's Dynamax have frames of their own, stacked with conditions. Works in
  double battles, with WoobleView, by touch and beside Touch Battle. Every hit lands as the Pokémon flashes, its own way: a scratch is a small spark and a flick,
  a heavy one a big burst that knocks the box back, a super effective or critical one shakes it with its sound, a punch drops the bar at once and a burn runs it down.
  A fainted Pokémon's box pops, breaks to
  pieces after a critical, super effective or one-hit knockout, or sinks away when poison, a burn or the weather did it. A battle in Papermon's Battle Scenes keeps
  Papermon's own boxes. Its menus have WoobOS's own sounds, and **Hit Numbers** turns off the numbers that fly off
  the boxes. Under Modern UI in WoobOS's options and in Settings > Features.
- **Drag to rearrange your party**: on the Pokémon menu, drag a Pokémon onto another with a finger or the mouse and the
  two trade places. On every game.
- **Button Hints** (Auto, On, Off; Auto unless you change it): the row at the foot of WoobOS's screens that says what each
  button does. On Auto it's hidden while you play by touch with no controller connected, and the screen gets the room. In
  WoobOS's options and in Settings > Display.
- **R-Bay and the GTS show what you already have**: a small Poké Ball by the name of a Pokémon whose species is in
  your party or Boxes. On every game.

- **Show Touch Pad**: with the game's touch pad turned off and no controller or keyboard in use, tap the screen and a
  button brings it back, at the title and in the game. Turning it off by touch in OPTIONS asks first. On every game.
- **UI Scale** and **Phone UI Scale** (Small, Normal, Large): how big everything is on the PC, WoobPad and the
  full-screen menus, buttons and pictures too. A phone held upright, or sideways and played by touch alone, has its own.
  Battle UI's HP boxes follow them too. In WoobOS's options and in Settings > Display.

### Changed
- **Every catch gets its page**, not only a species' first: a Pokémon you've caught before comes up with a Caught stamp,
  its level, gender, nature, ability and held item, and the question to nickname it (every game; HP and held item on the
  Game Boy games). On every game but the Game Boy's the page also says which box a catch went to, in place of the
  battle's message.
- **After a catch on a phone held upright**, the Pokémon, its card, the words and Yes / No sit together in the middle, and
  the Pokémon stays where it is while you type its nickname, which shows on its card.
- **The Casino's game wheel turns freely**: drag it with a finger or the mouse, or flick it to spin; it stops on the
  nearest game. The mouse wheel turns it too. Tapping a game still picks it.
- **WoobOS's options are sorted**, with one switch over them: **Modern UI**. On, it opens to everything WoobOS puts in
  place of the game's screens (Battle UI, Touch Battle, Touch START, Dialogue, Real Shops, the Pokémon Center, the
  Pokégear, Phone Calls and Modern Menus with its own switches); off, the game's own, all at once. Your choices are kept.
  An option your game has no use for isn't listed. The same in Settings > Features.
- **A new look for every screen**, after the battle and dialogue boxes: framed panels, glossy buttons and tabs, bold
  lettering, in every theme and on every game, the phone calls in the field too. Notifications wear their app's
  colour.
- **Dark** and **Retro Dark** are lighter: brighter panels and buttons, more of each screen's colour behind them. OLED
  stays black, with more colour too. Small words are brighter in all three.
- **Bigger on a phone held upright**: every full-screen menu, the PC and WoobPad are larger on tall screens, and small
  words are lifted the most. The Pokémon menu fills its cards with a large picture, the types by name and a wide HP bar;
  the summary's text, picture and rows are bigger too.
- **One set of buttons for a thumb**: on a phone held upright the way back, Close, the previous / next arrows, tabs, rows
  and menus are the same shape and size on every screen, from the summary and the Pokédex to Settings and the PC's apps.
  A tap a little beside a small button still counts.
- **Bigger on a phone held sideways**: played by touch, the full-screen menus, the PC and WoobPad are larger there too,
  with taller tabs, rows and arrows. Settings' sections and languages scroll.
- **Menus over a list** (the Pokémon menu's, the Bag's) no longer let the words under them show through.
- **WoobOS needs Gen1Recomp 0.4.22 or later**, the first one that knows the DS games. 0.4.35 is recommended for those.

### Fixed
- **A Pokémon won on R-Bay never arrives at a bad moment.** It waits while a scene, a battle, a Bug-Catching Contest or a
  Battle Frontier challenge is going on, when it could have been lost or have taken the place of a Pokémon someone was
  about to give you, and comes to you in the field or at the PC right after.
- Gold, Silver, Crystal: the Bug-Catching Contest keeps the game's own Pokégear in the START menu. WoobPad is there again
  once it's over.
- **Males are blue again** on every page: on a red or pink one the Pokédex's gender bar was one colour from end to end,
  and the ♂ sign in the Pokédex, Boxes, the summary and the Hall of Fame took the page's colour.
- The trainer card: the small words on the Silver and Gold cards' Badges and Records pages are dark, and can be read.
- **The game's messages on the Game Boy games**: two words no longer run together ("This isn't thetime to use that!") in
  the modern Bag and Pokémon menu, evolutions and a first catch's page.
- Switching in a battle: a Pokémon holding an item shows its matchup chips like the others. On a phone held upright they
  could be left out for want of room, and with bigger text on a wide screen too.
- **Options**: opening another mod's settings from its own row (WoobleDex, WoobleView, WoobleSpawns) and going back with
  B no longer lands on the game's old mod list.
- **Battle UI and Touch Battle**: WoobleDex's Type Hints turned off leaves the moves' effectiveness out here too, and a
  thrown Poké Ball no longer goes behind the wild Pokémon's HP box: the box clears while it flies past.
- The trainer card on Ruby and Sapphire shows the right trainer's picture.
- The Casino on a phone held sideways: the Cage's, the Dojo's and the lobby's words no longer run into each other, and
  the way to the Dojo is a bigger button.
- The dark themes: an evolution's flash and sparkles are white, and the nickname keyboard's Shift and Delete can be seen,
  a letter's paper is white and Condition's sheen is gold.
- The dark themes: the Bag's pocket pictures on the Kanto Gear's screen can be seen on every tab, not only the chosen
  one.
- **The Casino's lobby**: a long prize name no longer runs over its price.
- **The touch battle panel flashing**: with an older WoobleView (before 0.21.0) the panel and the touch pad took turns
  every frame. The panel stays up.
- **GTS**: the list of species to ask for can be dragged past its first page.
- **Button hints on a narrow screen**: a row too long for the screen is drawn a little smaller instead of losing its
  last hint.
- **The Pokémon menu**: ♂ and ♀ no longer touch the name.
- **The Bag on an upright screen**: an item's description starts under its name.
- **Kanto Gear's screen beside or under the game**: a menu opening there takes the larger side, where the battle's commands
  were.

## [1.5.6] - 2026-12-29

### Added
- **Forms in the Pokédex on the Game Boy games** with WoobleDex: a Pokémon with regional or other forms has a Forms
  tab, each form with a page of its own, as on the GBA games.

### Fixed
- **The Pokédex on the Game Boy games with WoobleDex**: Johto's list ends at Celebi and Kanto's at Mew, with the later
  Pokémon in the National one, and forms are no longer listed as extra numbers past 20000.
- **The Pokédex on the Game Boy games**: types are in your language, and words the game breaks at the end of a line
  are whole again ("luxurious", not "luxur- ious").
- **Where, with WoobleSpawns**: places with nowhere to fish are no longer listed for a rod, at level 0.
- **Meowth's tour of the Casino** makes its sound as it starts.

## [1.5.5] - 2026-12-28

### Fixed
- **Department stores with a translation mod**: a floor keeps the colours of what it sells (medicine, TMs, battle
  items) in any language, on every game.
- **Map Objectives with a translation mod** (FireRed, LeafGreen, Ruby, Sapphire, Emerald): Gym Leaders and the Elite
  Four are listed in any language.
- **Emerald's phone calls in Spanish**: who's calling is shown, with their picture.

## [1.5.4] - 2026-12-28

### Fixed
- **The Bag by touch**: swipe left for the next pocket and right for the one before, on every game. A pocket's tab
  tapped brings its list in from the side it's on.

## [1.5.3] - 2026-12-28

### Fixed
- **The Pokédex's Where with WoobleSpawns and a translation mod** (FireRed, LeafGreen, Ruby, Sapphire, Emerald): a
  Pokémon whose name the translation changes shows its places, in place of "not found in the wild".

## [1.5.2] - 2026-12-27

### Fixed
- Red, Blue and Yellow: WoobPad stays in the START menu with a translation mod on.
- **Place names with a translation mod.** Where a Pokémon is found, where it was met, the News, the Phone and the map
  show the translation's names on every game; they stayed English on all but Gold, Silver and Crystal. Accented
  capitals are written properly ("Ciudad Orquídea", not "Ciudad OrquÍdea"), in every name.
- The 3D map on Ruby, Sapphire and Emerald keeps its Pokémon Centers, Marts and Gyms with a translation mod on.

## [1.5.1] - 2026-12-27

### Fixed
- **Fair trades on the GTS.** Other Trainers' listings no longer swap a Lv. 49 Magmar for a Rattata of any level:
  they ask for a Pokémon in the same ten levels as theirs and about as rare, and offer Pokémon near your party's
  level. "Any level" is left to offers of Lv. 10 or less. The half hour's listings stay put when you catch
  something. A deposit asking for far more levels than it gives waits longer, or is never answered.

## [1.5.0] - 2026-12-27

### Added
- **Swipe between Pokémon.** On a Pokémon's summary (from the Pokémon menu, in battle, in Boxes) swipe left for the
  next one and right for the one before; on a Pokédex page the same, on whichever tab you're reading. By touch or
  with the mouse.

### Fixed
- Dragging up or down on a summary in Boxes scrolls it, as it does from the Pokémon menu.

## [1.4.0] - 2026-12-26

### Changed
- **The Pokémon Center is a monitor over the room**, in place of the full-screen counter. The nurse, her words and
  her machine are the game's own again; as she sets your Poké Balls on the machine, its monitor switches on over
  the field like a screen powering up, with your party as it came in, each row lighting as its ball lands and
  every health bar filling to full under the jingle, a heartbeat line beside each name. It wears your WoobOS
  theme, stands at the right of a wide screen and above the room on a tall one, and folds away by itself once the
  machine is done, on every game. The Pokémon Center option switches it.

## [1.3.0] - 2026-12-23

### Added
- **The Dojo** in R//OCKET.EXE, next to the Prize Vault (its glove plate, or SELECT there). Hitmonchan trains one
  of your party's stats on a heavy bag for R-Chips: +10, +50 or as much as it takes, at 50 chips a point, to 252
  a stat (510 in all on the GBA games; Stat Exp on the same scale on the Game Boy games). Reset EVs wipes every
  stat for 2,500 chips, after a second press. Each set shows in the Ledger.

### Changed
- **Volt Switch Slots no longer has its own way to the Prize Vault** (the Prizes button in its head, L / R). The
  Vault opens from the lobby: START, its door by the ticker, or the prize drop.

### Fixed
- **Rotom says hello once** when Volt Switch Slots opens: it finishes its line in the middle of the reels before it
  goes to its corner, rather than saying it again once there.

## [1.2.0] - 2026-12-23

### Added
- **Meowth's chips on the house.** At the end of his first tour of R//OCKET.EXE, Meowth hands over 500 R-Chips to get
  you started (once a save; a tour asked for again gives nothing). After that, the first time you open the Casino on
  a day, he slips you 100 more for coming back. Both show in the Ledger as gifts.

### Fixed
- **A move learned after an evolution** no longer ends its line with a stray `\p`; the same in the modern Pokémon
  menu's lines.

## [1.1.2] - 2026-12-20

### Fixed
- **Ultra Beasts and Paradox Pokémon are worth what they should be.** With WoobleDex, an Ultra Beast was priced
  like an everyday Pokémon on R-Bay and at the Cage (a Celesteela pawned for less than a Charmander). The Ultra
  Beasts and the six Paradox legends are priced as legendary Pokémon, the other Paradox Pokémon as prized ones.

## [1.1.1] - 2026-12-19

### Changed
- **Bone Club's commentary desk.** Marowak calls the fights from a commentary desk behind the ring, the ropes in
  front of it, with his microphone, a monitor and an ON AIR lamp that lights while he talks, at every screen size.
  He's drawn a little smaller than the fighters, being further back. His words show in the same panel as the
  Derby's announcers, with his name and face.
- **Quick exchanges get one line.** Blows traded faster than a line can be read are called as one exchange ("trade
  blows!") instead of a line for each hit; a critical hit, a knockout and the bout's big moments still get their
  own.

## [1.1.0] - 2026-12-19

### Added
- **R-Chips.** The casino's tables no longer take money from your wallet: everything is played with R-Chips, so
  you decide how much you bring to the tables and the rest of your money stays safe. One R-Chip is ₽10, and bets
  start at 1 chip. A save's casino records, Hold'em seat and free spins carry over, converted at that rate.
- **The Cage.** Persian's exchange booth, where R-Chips are bought: with money, with valuables from your Bag
  (Nuggets, Pearls, Star Pieces and the like, at 60% of their shop price) or by pawning a Pokémon, at about what
  it would fetch on R-Bay. A pawned Pokémon waits in a stall for seven days; buy it back for 10% more, in chips or
  in money. You're told the day before it goes. Chips cash back out to money for a 5% cut.
- **The Ledger.** Every chip that moved, newest first, on a till roll: chips bought and cashed out, each round at
  the tables, trades, pawns and prizes, with totals.
- **A host at every table.** Each table has a Pokémon running it, with plenty to say: Rotom at the slots,
  Hitmontop at the roulette wheel, Honchkrow dealing blackjack, Meowscarada dealing Hold'em, Passimian and
  Cinderace calling the races, and Marowak calling the fights.
- **Rotom's tricks.** Every so often Rotom takes a hand at the slots, changing form for the job: Nudge, Overcharge,
  Volt Switch, Mow, Wash, Hot Streak, Tailwind and Cold Storage. Rotom is the top symbol, and the pay table's
  second page lists the tricks.
- **The Murkrows keep count.** Blackjack deals from a two-deck shoe down to its cut card, and the Murkrows on the
  rafter over the table keep the count: the more of them, the more high cards still to come.
- **Cheer your pick on.** Three cheers a race: one pulls a stumbling runner together, and in the final stretch it
  gives a little burst, but two too close together only put it off its stride.
- **Hold'em's guests.** The three players at the table are Pokémon guests at a masked ball, each with a face that
  shows how the hand is going and a voice of its own (careful, wild, calls a lot, or steady).
- **Meowth's tour.** The first time you open the casino, Meowth walks you round the lobby. Tap him in his box (or
  press L) to see it again.

### Changed
- **The Casino is R//OCKET.EXE**, a Team Rocket terminal. The lobby lists the games down the left with the chosen
  one live on a monitor in the middle, its host inviting you in, your latest moves and a limited prize on the
  right, and doors to the Cage and the Prize Vault by Meowth's ticker. The casino's own bar takes the place of the
  window's title, with your R-Chips and tickets and a way back: [< EXIT] in the lobby, [< LOBBY] in a game.
- **New names:** Rocket Slots is Volt Switch Slots, Roulette is Rapid Spin, Blackjack is Murder's Count, Texas
  Hold'em is Midnight Masquerade, Rapidash Racing is Flame Body Derby, Live Fights is Bone Club, and the Prize
  Center is the Prize Vault.
- **The Prize Vault** is a vault: Gholdengo keeps it, the prizes sit in lit alcoves, and the one you choose is
  shown inside the open vault. Choosing a prize never buys it; only Redeem does. L and R turn the wall a page.
- **Midnight Masquerade's smallest table** has blinds of 1 / 2 chips (₽10 / ₽20), as half a chip can't be bet.
- **Flame Body Derby:** A cheers during a race; START (or a tap on the track) skips to the finish.

## [1.0.2] - 2026-12-16

### Fixed
- **Other mods' apps close like WoobOS's own.** An app from another mod that opens a screen of its own, such as
  Kanto Pinball, zooms back down into its icon with the closing sound when you leave it, on WoobPad as on the PC.
  Coming back to the PC from one of the game's screens, such as Oak's PC or placing a decoration, plays the closing
  sound too.

## [1.0.1] - 2026-12-15

### Fixed
- **Other mods' goods in the shops.** Something another mod puts on a Poké Mart's shelves, such as Diamond
  Digging's Mining Tools, is in WoobOS's shop too, on every game, with that mod's own picture of it. A key
  item like that is sold one at a time and shows Sold out once it's in your Bag.
- **Shops other mods open stay theirs.** A shop that another mod opens itself, such as Diamond Digging's fossil
  trader paid in Spheres, opens in the game's own shop screen, so it charges what that mod means it to. Only a
  shop clerk's counter opens WoobOS's shop.

## [1.0.0] - 2026-12-14

### Added
- **Phone calls ring.** On Emerald, a trainer calling while you're out walking shows up in a banner near the foot
  of the screen, "Incoming call from Cindy", with their picture: Accept or Decline, by button or by touch. Accept,
  and their words play in a small box there with their picture beside them. Declined calls are marked red in the
  Phone's Recents, where you can call them back. A call that's part of the story (Dad, Wally, Scott, Roxanne, your
  rival) can only be accepted. Phone Calls (OPTIONS > WOOBOS, or Settings > Features) turns the game's own call
  window back on.
- **Menu sounds of WoobOS's own.** Each kind of press has its own sound in every WoobOS menu and app: moving,
  choosing, confirming, backing out, turning a page, changing an option, a switch, a keyboard key, picking up,
  putting down, trading places, paying, and what can't be done. Opening and closing an app, the PC logging on and
  off, WoobPad coming out and going back, and notifications have theirs too, with their own for being outbid and
  for an auction lost. Holding a direction through a list ticks steadily. They are as loud as the game's SFX VOL.
  Menu Sounds (OPTIONS > WOOBOS, or Settings > Gameplay) turns the game's sounds back on. The Casino's tables,
  battles, cries and items keep the game's.
- **Pokémon trade places.** SWITCH in the Pokémon menu shows it: the two pictures shrink away as their words
  fade, then each one pops in at its new place with a bounce and its words follow.
- **The Pokémon menu's border glides.** The chosen card has a border that slides to the next one and grows or
  shrinks to it, as the Bag's does.
- **Haptics.** A light rumble on a controller, or a phone's own vibration, for what matters in WoobOS's
  screens: a Pokémon or an item put down, the next Pokémon, Pocket or page, something opened or switched,
  something that can't be done, a win, an evolution. Moving through a list stays quiet. As strong as the
  game's VIBRATION setting, and off with it or with the Haptics option (Settings > Gameplay).

### Changed
- **Decorate's categories are along the top**, as the Bag's Pockets are, where L and R turn them. On an
  upright screen they are a strip that slides sideways, by a finger or the arrow at each end. A category with
  nothing in it no longer offers Choose.

### Removed
- **No notification for a phone call.** On Emerald a call comes through by itself, so the banner after it
  said the same thing twice. The call is still in the Phone's Recents.

### Fixed
- **Calls in the Phone keep their sentences whole.** One longer than the game's two-line box was cut in two bubbles.
- **Trainers' pictures after the window changes size.** With some sprite mods on, the Phone's and Professor Oak's
  pictures went blank.
- **Notifications on the Game Boy games.** The banner over the field ran off the right of their narrower picture.
  It sits in the middle of it, all of it showing.
- **A long notification stays in its box.** A Pokémon, its route and where to read about it could run on past the
  banner's edge, most of all on WoobPad. It goes onto a second line instead.
- **The trainer card's picture on Android.** A phone or handheld's dense screen left only a piece of the
  trainer in the frame, a hand with its Poké Ball, or nothing. The whole trainer is there again.
- **Pictures on dense screens.** Items from other mods, the Decorate app's pictures and the Game Boy games'
  coloured sprites are drawn pixel for pixel there too, as on a computer.

## [0.36.0] - 2026-12-11

### Added
- **Screens move instead of switching.** In OPTIONS and MODS a page you open glides in as a drawer from the
  right, frosted glass over the page behind it that clears to its own background as it lands; backing out
  slides it away again. The modern menus do the same between the Bag, the Pokémon menu and a summary. The
  moves are quick (a screen in takes about four tenths of a second, out about two) and never quite the same
  length twice. The Retro themes
  dress it a Game Boy Advance's way: the drawer glides in with its hard edge and shadow, the page behind it
  dithers out, and the frame flashes as it lands.
- **WoobPad slides in, the PC fades in.** Taking WoobPad out brings it up from under the screen's foot, a little
  past its place and back; putting it away sends it back down. Turning on the PC fades the field to black, and
  the black lifts onto the PC as it boots; logging off fades it out the same way, back to the field. Coming back to either from one of the game's own screens is still at
  once.
- **Screens grow in.** The Bag, the Pokémon menu, a summary, the Pokédex, the trainer card, OPTIONS and MODS
  fade in while growing out from the screen's middle, and close the same way backwards -- from the START menu
  and in a battle, where the battle shows behind them. So do the 3D Town Map and Fly map, the PokéNav's Phone
  and Condition, the Radio, and a first catch's Pokédex page and nickname.
- **An evolution comes in like a dream.** The scene fades in soft, bright and a little bigger than the screen,
  then sharpens and settles to its own colours as it shrinks to its place; it leaves the same way.
- **Controls in glass.** OPTIONS > Controls opened the game's own screen; it's a page of OPTIONS on every game:
  each button with the key and the controller button it's on, A and then the one to use, SELECT (or the cross)
  to put one back, START to reset them all. The game's own rules are kept: a key another button had swaps with
  it, and a second press or Esc calls it off.
- **Hints show your own buttons.** The hints along a screen's foot were always the same round A, B, L R and
  arrows. They show what you're playing with: on a keyboard, the key each button is bound to as a keycap
  (Enter, Bksp, Esc, the arrow keys...); on a controller, that controller's buttons (a round A and B, the D-pad
  with its arms lit, flat LB and RB, Start and Back pills, named as on OPTIONS > Controls); on the touch pad,
  the pad's letters as before. They follow your bindings in OPTIONS > Controls and change the moment you pick
  up the other.
- **A choice's words swipe.** Changing an option with Left / Right (or its arrows) swipes the old words out and
  the new ones in, the way you turned it. The chosen row's ring glides from row to row, and a row flashes as it
  answers.

### Fixed
- **Boxes never loses a Pokémon.** In Drag mode a tap while A was held could drop the Pokémon in your hand, and a
  Pokémon that couldn't be put back when Boxes closed was let go; both stay in your boxes.
- **The trainer card** shows the Poké Ball picture behind its front and on its sticker, and your trainer fills
  the picture's frame instead of half of it (every game). On Red / Blue / Yellow and Gold / Silver / Crystal it
  grows in over the field, as the other screens do, not over black.
- **Selling with a full wallet** sends what doesn't fit to the Bank from every shop, and the Game Boy games' Mart
  shows the whole sale. Gold / Silver / Crystal pay for an odd number of an item as the game does.
- **Sold-out items** in the shops are greyed out with a "Sold out" tag and can't be bought.
- **Gold / Silver / Crystal:** Fly from the Map app closes the START menu behind it, and loading a checkpoint
  clears the GPS waypoint you had set after it.
- **Red / Blue / Yellow:** the GTS no longer lists Shiny Pokémon (those games have none), and Errands no longer
  name Steel or Dark types.
- **Notifications on the Game Boy games** no longer stop with an error.
- **Lists stay where you scroll them.** Errands and the GTS snapped back to the chosen row.
- **Saffron City on FireRed / LeafGreen's 3D map** takes waypoints and markers.
- **The Casino on the Kanto Gear panel:** saving while a round is still being shown keeps your win in the save, and
  a Blackjack or Hold'em hand still in play keeps its stake in the save, given back if that save is loaded. Auto and
  free spins stop while the panel is locked. Hold'em no longer folds you when you're all in and the cards are still
  coming, and a hand left over when you come back is settled. Live Fights asks at least ₽20 on a big favourite,
  where a ₽10 win would only pay your ₽10 back.
- **R-Bay** names types in WoobOS's words and in your language, and colours them by type.
- **Settings and Mail** turned upright act on what's on screen, and Settings' "minutes" follow a change of
  language.
- **The Pokédex:** turning upright with a page open shows the page; B in the search deletes without moving the
  cursor; the list doesn't scroll under the keyboard.
- **Condition:** taps on the list under the open Pokéblock case no longer reach it.
- **Errands:** a Pokémon with no room in the PC stays on its errand instead of vanishing, Call Back stays on the
  team you armed it on, and the picker's stars follow the board when it changes.
- **GTS:** closing the window during a search or a trade no longer skips a trade evolution.
- **Two-finger pinches** on the desktop and WoobPad no longer leave a ghost finger behind; a window closed while a
  finger is down no longer taps what was under it.
- **The summary's move types** are in your language on FireRed / LeafGreen / Ruby / Sapphire / Emerald.
- **Smoother:** font sizes share their files instead of loading them again, a resized window no longer makes a
  wallpaper every frame, the 3D map lets go of its pictures when it closes, and a kept 3D map or GPS route that's
  damaged or out of date is built again.

## [0.35.1] - 2026-12-11

### Fixed
- **Item pictures in the Bag on Red / Blue / Yellow and Gold / Silver / Crystal.** The Bag and the party's
  cards painted a grey tile with the item's first letter over each item's picture (a "?" for a name in
  Japanese); the pictures show again.
- **TMs and HMs named in another language** (a translated game or a language mod: わざマシン01, CT01) name the
  move they teach on Gold / Silver / Crystal and Red / Blue / Yellow, as English ones always did, and an HM
  named so can't be tossed or stored.
- **Gold / Silver / Crystal's TM / HM pocket is in the game's order**, TMs by number and the HMs after them, not
  the order they were picked up in.

## [0.35.0] - 2026-12-10

### Added
- **The Casino's Prize Center.** The prizes have a counter of their own, like an arcade's prize corner: a
  clerk behind the counter, every prize in a cubby on the wall with its ticket price on a tag, and the one you
  pick turning in a lit glass case beside it with its details and how many tickets it still needs. The clerk
  greets you, says when you're short and cheers when a prize is handed over. It opens from a button beside the
  lobby's ticker, START in the lobby, or L / R at Rocket Slots (B then goes back to the machine). It was a tab
  inside Rocket Slots before.

### Changed
- **Bets from ₽10 in every game of the Casino.** Roulette has ₽10 and ₽50 chips, Rocket Slots takes ₽10 to
  ₽1,000 a line, Blackjack, Rapidash Racing and Live Fights start at ₽10, and Texas Hold'em has a fourth table
  with blinds of ₽5 / ₽10 (₽1,000 to sit down). A kept seat at Hold'em stays at the same table, and free
  spins keep the bet that won them. Small Slots wins add up toward Rocket Tickets instead of being lost.
- **Prizes cost half the Rocket Tickets they did**, on every game.

### Fixed
- **MODS: a mod's description no longer covers its page.** It shows under the mod's switch alone, not again under
  Options, Version, Author, Kind and Games, and its card along the foot is at most four lines tall: a longer one
  scrolls slowly inside it, so the whole list stays in view. OPTIONS' descriptions get the same card.

## [0.34.0] - 2026-12-09

### Added
- **Every WoobOS option in the Settings app.** What was only in OPTIONS > WOOBOS is in Settings on the PC and
  WoobPad too, and it's the same switch in both places: change it in one and the other shows it. A new
  Features page holds what WoobOS takes over (the PC desktop, WoobPad, the Pokégear on Gold, Silver and
  Crystal, Real Shops, the Pokémon Center, Modern Menus with each menu's own switch under it). Display gains
  the 24-hour clock and the boot screen, and Map gains Map Objectives and Invert X / Y.
- **Hidden abilities, marked.** With WoobleDex's hidden abilities (its Ability Patch, Battle Bond), a
  Pokémon whose ability is its hidden one has a purple HIDDEN badge by the ability in its summary, on the
  lead's card in the Pokémon menu and in Boxes, on every game. On Red to Crystal the lead's card also shows
  WoobleDex's ability and nature, as on the GBA games.
- **Ash-Greninja in the Casino's prize corner.** With WoobleDex, one of the limited specials is Ash-Greninja
  as the Sun & Moon Special Demo gave it: OT Ash, ID 131017, level 36, male, Battle Bond, a Poké Ball, with
  Water Shuriken, Aerial Ace, Double Team and Night Slash, met in a fateful encounter. On FireRed, LeafGreen,
  Ruby, Sapphire and Emerald.

## [0.33.0] - 2026-12-07

### Added
- **Red, Blue and Yellow: Fly on the 3D map.** FLY from the Pokémon menu opens the 3D map of Kanto in place of
  the Town Map, and so does the TOWN MAP from the Bag and the maps on the houses' walls. Pick a town you've
  visited to fly there, as the game's own Fly map allows. The Map app on WoobPad flies too, once a Pokémon
  knows Fly and you have the Thunder Badge. Other mods that open the game's Fly map get this one. The
  Pokédex's AREA keeps the game's own map.

### Fixed
- **Settings > Map > 3D Town Map works on Gold, Silver and Crystal.** Switched off, Fly, the Pokégear's map
  and the walls' maps are the game's own again; it did nothing on those games.
- **Steel, Normal and Ice badges keep their colours in the Dark, OLED and Retro Dark themes.** These three
  types' colours are pale, and the dark themes turned them near black: a Steel Pokémon's type in the party's
  list was a blank dark square, and its name badge on the summary, the Pokédex, Boxes and the GTS a dim grey.
  Every type's badge is its own colour in every theme, with its symbol and name in white; so is a TM's type
  in the Bag and a team's types in Errands.

## [0.32.1] - 2026-12-05

### Fixed
- **Red, Blue and Yellow: Prof. Oak takes his parcel.** With Poké Balls in the Bag (the Mart app sells them
  from the first PC), or on Yellow with two Pokémon species owned (R-Bay, the GTS, a catch), Oak would only say
  "come see me sometimes" or rate the Pokédex, and the parcel could never be handed over: no Pokédex, and no
  way past Viridian's old man. He takes it whatever you carry, and a save already stuck there is unstuck: talk
  to him again. Your Poké Balls and Pokémon stay.
- **Red, Blue and Yellow: key items and HMs can be stored in the PC from Items.** These games keep everything
  in one Bag of 20 slots, and storing key items and HMs in the PC is how you make room. Items refused them
  ("Important items stay in the Bag"), so a Bag full of them had no room for the Secret Key in the Pokémon
  Mansion, a drink for Saffron's guards, or an HM. They go into the PC and come back out as the game's own PC
  does it; tossing them is still refused.

## [0.32.0] - 2026-12-04

### Added
- **The Casino.** The Slots app is the Casino: a lobby of Team Rocket's games, all played with your money.
  Rocket Slots is there as it was (your tickets, free spins and home-screen spot carry over), with five more:
  - **Roulette:** a wheel of 0 to 36; chips on numbers, red or black, odd or even, 1-18 or 19-36, dozens and
    columns, as many spots as you like.
  - **Blackjack:** hit, stand, double, split; a blackjack pays 3 to 2, the dealer stands on 17.
  - **Texas Hold'em:** no-limit against three players with their own styles, at three tables (₽5,000,
    ₽25,000 or ₽100,000 to sit down). Your chips wait at the table until you cash out.
  - **Rapidash Racing:** six Rapidash and Ponyta race as you watch; bet to Win or to Place.
  - **Live Fights:** two Pokémon fight in the ring in real time, with odds from their stats, IVs and types.
    A favourite may nod off, look away or show off, an underdog may find a second wind: upsets happen.
  The lobby is a floor of doors, each showing its game being played, with what's on there now (the last
  number, a seat kept at the Hold'em table, free spins waiting), your best win at it, and a news ticker called
  by Meowth. Every table has the glass themes' look: the game's name on a lit sign, slanted plates and tabs in
  the game's colour, light across what's chosen, plates that slam in for a win, a knockout or a photo finish.
  A long shot's win at any of them (ten times the stake or more) gives Rocket Tickets for the prize corner.
  The fighters and racers are PMD SpriteCollab's sprites (docs/sprite-credits.md). On Kanto Gear the tile is
  CASINO.
- **The PC's light strips in your colours.** Settings > Display > Light Strip: Default (the pad's blue), Single
  Colour (red, orange, yellow, green, blue, indigo, violet, pink or white) or Multicolour, a theme flowing along
  both strips as one band: Rainbow, Pastel, Spring, Summer, Fall, Winter, Aurora, Ocean, Sunset, Neon, Fire or
  Poké Ball. The row under Light Strip picks the colour or the theme.

### Fixed
- **Words in the screen's colour read in the Dark and OLED themes.** A blue or an indigo screen's chosen row,
  values and links (Settings > Display's were near black on black) are drawn lighter on the dark, still in
  their colour.
- **Settings' values stay inside their boxes.** Appearance, Text Size and Typeface's box is as wide as its
  longest choice, so "Retro Dark" and the longer names in other languages no longer wrap onto a second line over
  its edge with the pixel typefaces or bigger text.

## [0.31.2] - 2026-12-03

### Fixed
- **TMs and HMs named with their move in the Mart and Items:** selling from the TM Case, at a shop counter that
  sells TMs, and on both sides of the Items window, each one says its move ("TM01 Focus Punch"), as the Bag does,
  on FireRed, LeafGreen, Ruby, Sapphire and Emerald.
- **A screen's colour changes in one smooth blend.** Turning the Bag's pocket, moving down the GTS or the party,
  paging the Pokédex: the chosen row, tabs and buttons go straight from the old colour to the new one. They used to
  flicker through three or four colours on the way.

## [0.31.1] - 2026-12-03

### Changed
- **Brighter warm colours.** On a yellow or orange screen (the Phone, the GTS, Slots, an Electric or a Fire
  Pokémon's pages) the chosen row, tab and button are a gold or a bright orange. They were a dark mustard and
  a brown. Every screen's colour is a little more vivid.
- **Rocket Slots, dressed up** (the odds and the pays are as they were):
  - **Symbols you can tell apart.** Cherries, a green gem and a violet 7 take the places of the Great Ball, the
    Ultra Ball and the Master Ball, so no two symbols share a shape. They look the same on every game.
  - **The lines, numbered.** Every line has a numbered tag beside the reels, next to the row it starts or ends
    on, lit in its colour while you play it. A winning line runs from its tag, which glows.
  - **A sign.** ROCKET SLOTS sits on a slanted red plate in a gold rim with the R at its head and bulbs running
    along its edges: slowly while it waits, racing while the reels roll, flashing on a win.
  - **Readouts.** Balance, Win and Bet sit in dark wells and roll to their new amounts.
  - **Slanted tabs** for Slots / Prizes and the lines, as in the other windows, and the SPIN button breathes
    while it waits, a ring going out from it now and then. In the Dark and OLED themes its arrows, and the
    Bonus coin's star, stay white.

## [0.31.0] - 2026-12-03

### Changed
- **The Light, Dark and OLED themes look less like a desktop computer and more like the newer Pokémon games.**
  The home screen, the dock and the menu bar are as they were; the windows and menus are what changed:
  - **Each screen in a colour of its own.** The blue that marked every chosen row, link, button and focus ring
    is the screen's colour instead: the Pokémon's type on its summary, in the Pokémon menu, Boxes and the
    Pokédex, the pocket's in the Bag, the app's in its window. Pale colours are deepened so white words still
    read on them; a yellow turns amber.
  - **Slanted title plates and tabs.** A window's title strip is a slanted tab in the app's colour with its
    picture and name, sliding in as the window opens, and one round close button at the right end in place
    of the three lights. The Bag, the Pokémon menu, the summary, OPTIONS and the full-screen apps have their
    title on a slanted plate. Tab strips are slanted, the chosen tab filled in the screen's colour.
  - **A livelier background.** Dots in the screen's colour thin out from the top right corner and two slanted
    bands of light drift across, over the soft lights. Two slanted bands of light sit behind the Pokémon's
    picture on its summary and its Pokédex page, and at the end of the chosen card in the Pokémon menu.
  - **Small motion.** A light crosses the chosen row and a focused button every few seconds. The money in the
    menu bar rolls to its new amount after a purchase or a sale.
  - **Notification banners** end in the app's colour, cut on a slant. Over an open window they sit under its
    title strip, clear of the close button.
  - **The PC:** two strips of light under the screen, running faster while an item crosses the pad; the ring
    round the power button is a status light (green, the pad's blue while it works, amber while a notification
    waits unread); speaker slots at the shelf's ends. WoobPad has a status light by its camera.
- **Rubik is the typeface until you pick one.** It is rounder than Inter and closer to the newer games' own.
  If you chose a typeface in Settings > Display, yours is kept; Japanese stays in Inter. Leaving a Retro theme
  gives back the typeface you had before it.

### Added
- **An ability's description on the Game Boy games:** with a WoobleDex that offers it, the summary says what
  the Pokémon's ability does under its name.

## [0.30.1] - 2026-12-02

### Fixed
- **WoobleDex's natures and abilities on the Game Boy games:** with WoobleDex on, the summary in the Pokémon
  menu and Boxes on Red, Blue, Yellow, Gold, Silver and Crystal shows each Pokémon's nature (with the stats it
  raises and lowers, marked on the Stats tab) and ability, as the game's own summary does with it. On Red,
  Blue and Yellow it also shows WoobleDex's gender, held item, and Special as Sp. Atk beside its Sp. Def.

## [0.30.0] - 2026-11-30

### Added
- **Retro and Retro Dark themes:** two more choices under Theme (the mod option, or Settings > Display >
  Appearance). Every WoobOS screen after the GBA games' own menus: flat cream panels, navy in Retro Dark, with
  hard two-tone frames, square corners, hard shadows under menus and sheets, and slowly sliding diagonal stripes
  behind them in the Pokémon's type colours. Nothing is frosted or blurred. The Pokémon Center keeps its own
  look.
- **A retro-futuristic PC in them:** the monitor is a chamfered console with two accent stripes, vents, status
  lights and a square power key, cream in Retro and gunmetal in Retro Dark, on a deck in front of a dark gridded
  wall; WoobPad has a matching body. Light, Dark and OLED keep the aluminium monitor.
- **An item lift:** in the Retro themes items don't materialise on the pad. A hatch in the deck, framed in
  hazard stripes, has a lift: an item you withdraw or buy comes up on its plate, one you deposit or sell is set
  down and taken below, and Boxes' Poké Ball rides it up and down.
- **A pixel typeface with them:** choosing a Retro theme switches the typeface from Inter to Pixelify Sans
  (DotGothic16 in Japanese); going back to Light, Dark or OLED switches it back. A typeface you chose yourself
  is left alone, and the Typeface row still changes it.

## [0.29.0] - 2026-11-30

### Added
- **Galar Rising's dens choose from Boxes:** a den's PC opens WoobOS's Boxes full screen, every box as the
  game's Withdraw shows them, with Choose and the summary on each Pokémon, and Eggs and fainted Pokémon dimmed. Nothing in your
  boxes moves. With the Desktop option off it's the game's own PC, as before. Other mods can ask for a
  Pokémon the same way.
- **Swiping a notification away:** swipe a banner up, over the field, the desktop or WoobPad, and it slides out
  of sight. It stays in the notifications list until you clear it there. A banner holds still while your finger is
  on it.
- **A choice of typeface:** Settings > Display > Typeface: Inter, Pixelify Sans and DotGothic16 for a pixel look, or
  Nunito, Rubik and Lexend. Only the ones that have your language's letters are offered (Inter and DotGothic16 in
  Japanese); one chosen in a language it can't write stays Inter until you switch back.
- **Kanto Contests' move categories:** with Kanto Contests installed on Red, Blue, Yellow, Gold, Silver or Crystal,
  the summary shows the chosen move's contest category (Cool, Beauty, Cute, Smart or Tough), as Ruby, Sapphire and
  Emerald's summary does.

### Changed
- **A new typeface:** WoobOS's screens are set in Inter, with a true semibold for titles and names. The game's own
  text is unchanged.
- **New artwork across the menus:** Elginive's type symbols in the Pokémon menu, the summary, the Bag and the catch
  and evolution pages; type badges with the type's name on them, in every language; a picture for each of
  the Bag's pockets; new ♂ and ♀ signs, sparkles, matchup chips in a battle's switch, the Poké Ball turning behind
  pages and the trainer card's stars. All sharp at any size.
- **The trainer card's badges:** each badge's glass sheen is round, inside its socket; a pale oval stuck out
  behind every badge before.
- **Choosing Pokémon in Errands and the GTS:** the party has a page of its own, the first, then a page for each
  box (L / R or the arrows), so a party Pokémon is never mixed in with a box's. A team for an errand can come
  from several pages. Lists of every Pokémon at once (answering a GTS listing, Condition's Search) say under
  each name whether it's in the party or which box it's in.

### Fixed
- **Other mods' choices in the Pokémon menu on Red, Blue, Yellow, Gold, Silver and Crystal:** a choice another mod
  adds, like QoL Comp's or QoL Toggles' Rename and Relearn, did nothing when picked. It works now, and so does a
  field move a mod offers to a Pokémon that doesn't know it. On every game the card shows the change at once (a
  new name, say), and a mod's choice is written like the others ("Rename", not "RENAME").
- **The Poké Ball on the PC's pad in the Dark and OLED themes:** its white half came out black. It keeps its own
  colours in every theme, as the items crossing the pad already did.
- **Catching with the party and the box full on Red, Blue, Yellow, Gold, Silver and Crystal:** the games refuse a
  Poké Ball when the party and the current box are both full, however much room the other boxes have. A wild
  battle now moves the current box on to the next one with room first, and so does a catch that fills it.
- **Boxes' pictures after a change of window size:** changing Faithful Resolution (or docking a Switch) left the
  picture of any Pokémon already looked at in Boxes blank until the game restarted. They're drawn again.

## [0.28.0] - 2026-11-26

### Added
- **The trainer card, modern, on every game:** START's trainer card full screen in glass, a foil card in its
  tier's colour (Classic, Bronze, Silver, Gold or Black: the game's own stars on FireRed to Emerald, worked out
  the same way from badges, the Champion and the Pokédex on Red to Crystal) that turns over in perspective. The
  front has your trainer, name, ID, the Hall of Fame, money, the Pokédex, play time, stars and badges; a page of
  badges has each in a glass medallion with its Gym Leader (and their faces on Red to Crystal; Johto and Kanto
  on Gold, Silver and Crystal); the records have link battles, trades, the game's own counts, Emerald's contests,
  Pokéblocks and Battle Points, and your party. A holographic shimmer, a holo sticker, a tall card held upright.
  Modern Menus' "- Trainer Card" switch turns it off.
- **Norwegian (Bokmål):** WoobOS in Norsk bokmål, chosen in Settings > Language.

## [0.27.0] - 2026-11-23

### Changed
- **MODS:** each mod shows an On or Off chip by its name (a green dot or a grey one) and an arrow to its
  page, where its switch is, instead of a switch in the list. The line under a name only appears when it says
  more than on or off. The list has no description card along the bottom, so it stays whole while you move
  along it; a mod's description is on its own page.
- **Map Objectives:** on a wide screen, a long list runs down the right side to the bottom with the place's
  card beside it; held upright, it goes across the top in two columns. A line too long for the window goes on to
  the next instead of running past its edge. When even that can't hold everything, "+N more" opens the window
  across the map (tap it or press SELECT; tap, SELECT or B closes it).
- **Map Objectives' shops say what they sell:** each department store floor by its counter ("Dept Store - TMs -
  4F", "Dept Store - Battle Items - 3F"; a floor with two counters lists both), listed from the bottom up with the
  rooftop last, the same every time; Slateport's market stalls the same way ("Market - Vitamins"); and the people
  and machines that sell a few things on their own are listed too: Mt. Chimney's "Vendor - Lava Cookie", Gold,
  Silver and Crystal's vending machines ("Dept Store - Fresh Water, Soda Pop, Lemonade - 6F"), Moomoo Milk and
  Mahogany's RageCandyBar. Every game, from what each counter actually stocks.
- **Choosing a move to forget (or for an item) on a short screen** (Kanto Gear's, a phone held upright): the
  summary opens at its top with the Pokémon in view. It scrolls down only as you move down the moves, and a
  drag back up stays where you leave it.

### Fixed
- **MODS with Cleaner Mod Options:** the mods its HIDE DISABLED and HIDE OTHER GAMES settings hide are hidden
  in WoobOS's MODS too, as in the game's own list.

## [0.26.1] - 2026-11-23

### Changed
- **Kanto Gear Battle Menus is on to begin with:** with Kanto Gear showing its own screen, a battle's Bag,
  Pokémon menu and summary open there without looking for the switch.

### Fixed
- **A catch's page with Kanto Gear on:** a controller's A and D-pad reach the page and its "Give a nickname?"
  question; Kanto Gear's battle panel took some of them. Kanto Gear also steps aside while the page, an evolution
  or the naming keyboard is up.
- **A catch's page on a small screen:** its card stays clear of the Yes / No buttons, and leaves out the Pokédex
  entry rather than cutting it off when it can't fit.

## [0.26.0] - 2026-11-23

### Added
- **Red, Blue, Yellow, Gold, Silver and Crystal:** choosing a move to forget is the modern summary (a level up, a
  TM, an evolution, the Move Tutor, in battle too); Crystal's Move Tutor and every Pokémon a script asks for (the
  Day Care, the Name Rater) pick from the modern Pokémon menu; Gold, Silver and Crystal's mail READ and TAKE from it;
  SELECT reorders the Bag, and Gold, Silver and Crystal's items can be registered from it.
- **Red, Blue, Yellow, Gold, Silver and Crystal:** an Ether, a Max Ether or a PP Up asks which move on the modern
  summary, in the Bag's window or full screen, in battle too; so does Blackthorn's Move Deleter.
- **MODS in glass, every game:** the installed mods in a section for each kind, each with its switch and where it
  stands; a mod's own page with its options, load order, version, maker, games and what it may touch; the manager's
  questions (a mod another needs, a conflict, an experimental mod) on a sheet; a change waiting for a restart offered
  at the top with undoing it; the game's own manager a row away, for profiles. Its own switch under Modern Menus.
- **Map Objectives:** Red at Mt. Silver on Gold, Silver and Crystal, ticked once he's beaten.

### Fixed
- **Evolution on Red, Blue, Yellow, Gold, Silver and Crystal with WoobleSpritePack:** the new Pokémon's picture is
  the new Pokémon, not the old one again. Red, Blue and Yellow's stats card has five rows, one Special.
- **Red, Blue and Yellow's Bag:** SELECT moves one stack of an item, its count with it, not every stack of it.
- **Map Objectives:** Gold, Silver and Crystal's Lucky Number Show by its name; Ruby and Sapphire's Name Rater
  found; the Pokémon League's Poké Mart by that name; a small window runs its shops and people together on shared
  lines before it needs "+N more".
- **Touch:** the game's touch buttons stay out over an evolution and a catch's page (the page above them on a phone
  held upright); the naming keyboard keeps the whole screen.

## [0.25.0] - 2026-11-22

### Added
- **Map Objectives on Red, Blue, Yellow, Gold, Silver and Crystal:** the 3D map's window of a place's story moments,
  Gym Leaders and Elite Four, key items, people and shops, ticked once done, read from each cart's own maps and
  scripts (a cave's or a tower's under the place it opens onto); Gold, Silver and Crystal's story told in its own
  moments (Prof. Elm's Pokémon, the Slowpoke Well, the Radio Tower, the legendary beasts, Ho-Oh and Lugia...).
- **OPTIONS in glass on Red, Blue, Yellow, Gold, Silver and Crystal:** every option the game's own screen has, on
  its pages, with whole names, switches and arrows; other mods' rows tagged under "Added by mods"; each mod's
  options page as a tree with descriptions, from OPTIONS or the mod manager.
- **Evolution, a first catch's page and the nickname keyboard on Red, Blue, Yellow, Gold, Silver and Crystal:**
  an evolution full screen with its stats card (Red, Blue and Yellow's Special on both rows), the moves after it
  the game's own; a first catch's Pokédex page with its question; every Pokémon's nickname on the phone-like
  keyboard (a catch, a gift, an Egg, the Name Rater).
- **The modern Bag, Pokémon menu and summary on Red, Blue, Yellow, Gold, Silver and Crystal:** from the START
  menu, in battle and wherever the game asks for a Pokémon; the switch screen's type matchups and a Ball's catch
  chance in a wild battle; field moves, SWITCH and held items (Gold, Silver, Crystal) as each game does them; an
  item's USE the game's own, its words and its choice of Pokémon in the same glass.

### Fixed
- **OPTIONS:** a mod's row added to the top page another way than the engine's hook (Vivid Worlds' page) is tagged
  with its mod's name and sits under "Added by mods", like the others.
- **With OmniUI on Red, Blue, Yellow, Gold, Silver and Crystal:** its menus don't draw over WoobOS's screens, and
  WoobOS's keyboard isn't taken for the game's own.

## [0.24.0] - 2026-11-22

### Added
- **Map Objectives on the 3D map** (FireRed, LeafGreen, Ruby, Sapphire, Emerald): a small window for the place
  under the cursor with its story moments, its Gym Leader and the Elite Four, the key items handed out there, its
  notable people (Move Tutors, Relearner, Deleter, Name Rater, Day Care, trades) and its shops, each ticked once
  done; read from the game's own maps and scripts. The option Map Objectives: Enabled (story ahead as ???),
  Spoilers, Off.
- **Type matchups when switching in a battle**: beside each Pokémon's types, a sword chip (the best its own
  damaging moves do to the foe) and a shield chip (the most the foe's types do to it), as 4x, 2x, 1x, 0.5x, 0.25x
  or 0x, green when good for you, red when bad, blue at 1x and grey at 0x; the worse of two foes in a double battle; by the type chart.
- **OPTIONS in glass** (FireRed, LeafGreen, Ruby, Sapphire, Emerald): every option and page the game's screen has,
  with whole names, switches and arrows; the rows other mods add set apart under "Added by mods", each tagged; each
  mod's own options page there too (from its row or from MODS), its options as a tree under the one that shows
  them, the chosen one's description along the bottom. A switch under Modern Menus: Options.

### Changed
- **The 3D map's cursor** settles onto a nearby town or landmark from a little further off, and a little quicker.
- **The Pokémon menu on Kanto Gear's screen** in a battle: a smaller title and names, in proportion to the rest.

### Fixed
- **The GPS and Route 111's desert** (Ruby, Sapphire, Emerald): the desert waits for the Go-Goggles, as the
  sandstorm does; until then the route goes around by Fiery Path, or marks the spot with a Go-Goggles sign.
  When a place can't be reached yet, the route takes the way that needs the fewest things you don't have.

## [0.23.0] - 2026-11-22

### Added
- **Evolution, full screen** (FireRed, LeafGreen, Ruby, Sapphire, Emerald): the game's own steps and timing --
  its words, the cry, the music, the old and the new Pokémon trading places as silhouettes faster and faster,
  B to stop it -- under a night sky lit in the new Pokémon's colours, with turning rays, sparkles swirling round
  it in front and behind, a flash that breaks into a ring and a shower of stars, the new Pokémon popping out in
  colour and its name and types dropping in, then a card of its stats counting up from before to after with what
  each gained (the games show none). The moves it learns at its new level follow there. A switch under
  Modern Menus: Evolution.
- **After a first catch, its Pokédex page in glass** over its types' colours: the Pokémon out of its Ball's light, a Registered stamp,
  its number, category, types, height, weight and entry, then the game's question to nickname it; the battle
  doesn't ask again.
- **A modern keyboard for every Pokémon's nickname** (a catch, an Egg, a gift): capitals, then small letters,
  and the game's own marks; a catch sent to the PC says so after. A switch under Modern Menus: Catch & Name.

### Changed
- **The G-Max Factor is a mark,** the Gigantamax cloud in place of the "G-Max" label, in Boxes and a Pokémon's
  summary; with Galar Rising, under its picture in the Pokémon menu too, a battle's switch included.

### Fixed
- **A Pokémon's summary on a short screen** (Kanto Gear's, a phone held upright): choosing a move -- to forget
  one, or to reorder -- scrolls the list with the choice, the question, all five moves and the chosen one's power,
  accuracy, category and words in view when they fit;
  before, only the first two showed, the rest hidden below. Changing tabs scrolls to the tab's card.
- **L and R on Kanto Gear's screen in a FireRed or LeafGreen battle** switch the summary's tabs; the game's Help
  took them.

## [0.22.0] - 2026-11-22

### Added
- **A switch for each modern menu,** under Modern Menus in the options and shown only while it's on: Pokédex,
  Bag, Pokémon Menu, Summary and Battle Menus (the Bag, Pokémon menu and summary in a battle). Kanto Gear
  Battle Menus sits with them. Modern Menus off turns every one off, the Pokédex too.
- **By touch, what only a button reached:**
  - The Bag: Reorder in an item's menu (as SELECT), then tap where it goes; Skip, where Close is, stops a
    Teachy TV or Pokédude lesson (as B).
  - The Pokémon menu: Skip stops the Pokédude's lesson.
  - The Pokédex from the START menu: Classic at the top right opens the game's own (as START).
  - The Mart and R-Bay: hold - or + to count faster, by tens after a moment (as Up / Down); tap the number for
    as many as you can buy or all you have to sell, or the most you can bid (as SELECT).
  - The GTS: Cancel on the Pokémon you want (and a tap outside it), the way back to the species from the
    levels, and a Back while choosing your Pokémon.
  - The News: the card's left edge goes back a story (as Left).

### Fixed
- **Playing by touch alone** (a phone or tablet with no controller):
  - The game's on-screen buttons come back for one of the game's own screens opened over the Bag or the
    Pokémon menu: an evolution, the mail reader, Check Tag, an item's own screen (the Town Map item, the Fame
    Checker, the Pokéblock Case), Teachy TV's TM Case lesson. They wait on A and B, and could leave you stuck.
  - The on-screen buttons stay up to play PC Games.
  - Held upright, the Town Map, the Fly map and PC Games stop just above the on-screen buttons, as the game
    does; sideways they fill the screen, the buttons along its sides as in a battle.
  - The PC's and WoobPad's Map app puts the buttons away again: it's all touch (its close button, the 3D button,
    pinch and drag).

## [0.21.2] - 2026-11-22

### Fixed
- **The 3D map on a phone or tablet with no controller:** the game's on-screen buttons stay up over it (the Town
  Map, the Fly map, and the Map app on the PC and WoobPad), so START, SELECT, L and R can be pressed there.

## [0.21.1] - 2026-11-22

### Added
- **Sorting the Bag:** START, or the Sort button by Close, sorts a pocket by name or by type (the game's own
  order, the medicine together, then the field items, the hold items). FireRed and LeafGreen's TM Case and
  Berry Pouch keep the game's order, as they do on the PC's Items.

## [0.21.0] - 2026-11-21

### Added
- **Catch chance:** in a wild battle, the Bag's Poké Balls show each Ball's chance to catch the Pokémon in
  front of you, worked out the game's own way (its HP, its status, the Ball's own rules). None is shown in a
  trainer battle, in the Safari Zone, during the catching lessons, or when another mod decides catches.
- **Kanto Gear Battle Menus** (an option, off unless you turn it on): with Kanto Gear showing its own screen (a
  second display, or beside the game), a battle's Bag, Pokémon menu and summary open there, laid out for its
  shape with larger text, and the battle stays on the game's screen. Kanto Gear steps aside while one is up
  and comes back when it closes.

## [0.20.0] - 2026-11-20

### Added
- **A menu for any spot on the 3D map:** A (or a tap on the land, or a second tap on a place) opens it, with
  Fly (a visited town, when you can Fly), Set Waypoint and Place Marker. START zooms in its place; on the
  START menu's Town Map, START still opens the classic map and the menu has Zoom.
- **Markers on the map** (every game): a Flag, Star, Berry or Poké Ball anywhere, up to 20, one per town or
  landmark. They stand upright facing you whichever way the map is turned, never shrink out of sight as you
  zoom out, and glow at night. Each save keeps its own.
- **The GPS** (FireRed, LeafGreen, Ruby, Sapphire, Emerald, Gold, Silver and Crystal): Set Waypoint draws a
  glowing line along the shortest walk to that town, landmark or spot, through caves, forests, gatehouses,
  tunnels, Mt. Chimney's cable car, the Magnet Train and the S.S. Aqua, a light running along it; a cave or
  tunnel is a dotted line between its doors. Water counts once you have Surf ("No suitable route found.
  Requires Surf" until then); somewhere only Fly reaches (or a boat, on FireRed, LeafGreen, Ruby, Sapphire and
  Emerald) says "No Route Found". It keeps to the story's way: Cut trees, Rock Smash rocks and Strength
  boulders (and on Gold, Silver and Crystal whirlpools and waterfalls) stand in the way until you can use that
  HM, and then the shortcuts they open are taken. Where the only way goes through one you can't use yet, the
  route is still drawn, with a sign on the spot and the HM named when it's set. On Gold, Silver and Crystal
  the story's roadblocks are signed the same way until they're out of the way: Sudowoodo, the Snorlax by
  Diglett's Cave, Team Rocket holding Mahogany Town's east road, Victory Road Gate's guards and its Badge
  check, the Cycling Road's Bicycle, the Magnet Train's Pass and the S.S. Ticket. Arriving clears it with a
  notification, and so does flying anywhere.
- **Overworld GPS** (an option, and in Settings > Map; off unless you turn it on): a small glass arrow by the player on the
  field, pointing to the next exit, ladder, hole or door on the way to the waypoint, with a mark over it
  once it's in sight.

### Changed
- The 3D map's cursor is pulled onto a town or landmark only when let go right by it, and glides there more
  gently.
- With WoobleSpawns 0.18.0 or later, the Pokédex's Where tab shows its own odds for each place, exactly as it
  draws its wild Pokémon: right on Red, Blue and Yellow, with Time of Day Spawns, and for the Good and Super
  Rods on Gold, Silver and Crystal; a Pokémon met at several times of day shows every level it's met at.

## [0.19.0] - 2026-11-19

### Added
- **Dark and OLED themes:** the Theme option (OPTIONS > WOOBOS, or Settings > Display) turns every WoobOS
  screen dark (deep greys) or OLED (true black grounds) in place of Light: the desktop and WoobPad, every
  app, the Pokédex, the Bag, the Pokémon menu and summaries, the shops, the maps' cards and the
  notifications. Prices and other coloured words take a lighter shade, easy to read on the dark. The Pokémon
  Center keeps its own colours; the market stalls keep their scene for the time of day, the panels dark below it.
- **The Pokémon Center's window shows the sky for the time of day:** blue with a little sun and faint rays by
  day, a sunset from cool overhead to warm at the horizon in the evening, and a few twinkling stars at night.
- **A Size tab in the Pokédex** for each Pokémon you've caught: a height chart in glass, the Pokémon beside a
  trainer's silhouette (1.7 m, 5'08"), both drawn to one scale on one line. A Gyarados towers over the
  trainer and a Pikachu comes up to his knees; lines across the back mark the heights in metres, with feet
  on the right, and each one's height is written under it. With WoobleDex installed, each Pokémon stands as tall
  and as wide as its picture really is (an Onix's 8.8 m is a length: it stands 3.8 m tall, "8.8 m long");
  without it, the game's own Pokédex height.

### Fixed
- The Mart's clerk (the Mart app and every shop counter) is drawn from another mod's NPC sprite set when
  one is on, such as Facets': on Red, Blue, Yellow, Gold, Silver and Crystal he was always the game's own,
  and on FireRed, LeafGreen, Ruby, Sapphire and Emerald the Mart app kept whichever clerk it saw first.
  A set chosen or turned off shows on the next visit.

## [0.18.0] - 2026-11-19

### Added
- **A WoobPad option** (OPTIONS > WOOBOS): turn it off and WoobPad leaves the START menu, notification
  banners stop showing over the field (the PC's desktop still shows them), and the PokéNav (Ruby, Sapphire, Emerald) and the Pokégear (Gold, Silver, Crystal) are back in their
  rows as the game's own. Fly and the wall maps on Gold, Silver and Crystal still follow the Pokégear option.
- **Item pictures on Red, Blue, Yellow, Gold, Silver and Crystal** when you've also imported Emerald,
  FireRed or LeafGreen: the Mart, the Bag and the other apps show that game's pictures for the items (a TM
  as a disc in its move's type's colour). Without one, each item is a tile in its pocket's colour, as before.
- **A notice after the update** on FireRed, LeafGreen, Ruby, Sapphire and Emerald: the first time you're out in
  the field, a glass card asks whether to use the new menus for the Bag, the party and the summary, and tells
  you where to change it later. It shows once.
- **WOOBOS in the OPTIONS menu** on every game: straight to WoobOS's own options, and B back to OPTIONS.
- **The Pokémon summary** on FireRed, LeafGreen, Ruby, Sapphire and Emerald: from the Pokémon menu in
  the field and in battle, a Pokémon's summary opens in the same glass as the Boxes' (its picture, info,
  stats with IVs and EVs, moves, moves reordered outside battle). Choosing a move to forget (a TM, a
  level up, an evolution, the Move Tutor, Relearner and Deleter) happens there too, the new move below
  the four. The Modern Menus option turns it off.
- **The Pokémon menu** on the same five games, in the same glass: six cards over lights in the chosen
  Pokémon's colours (the lead's big with its picture), each with its level, HP bar, status and held item.
  A on one: its summary, its field moves, Switch, Item (give, take) or Mail (read, take); in battle Shift
  or Send Out, the game's reasons when it can't. An item used from the Bag (HP bars filling, the game's
  words, a TM's able / not able / learned on each card, a Rare Candy's new stats, evolutions) and an item
  given to hold happen there too. Choosing a Pokémon for someone (the Day Care, a trade), choosing a team
  (the Battle Tower and Frontier: Enter / No Entry, its place on each card, Confirm with how many) and
  the Move Tutor (each card able / not able / learned) happen there too.
- **The Bag** on the same five games, in the same glass: each pocket a page with tabs (FireRed /
  LeafGreen's TM Case and Berry Pouch as pages), the chosen item's picture, words and count beside the
  list, a TM's move by name with its type, power, accuracy and PP. Use (an item on a Pokémon opens the
  Pokémon menu over the Bag; bikes, rods, Repel, Escape Rope, the VS Seeker, the Itemfinder and the flutes
  as in the game), give, toss with how many, register, and SELECT to reorder a pocket. In battle: medicine
  on a Pokémon with its HP bar filling, X items, Poké Balls. The Pokémon menu's Give chooses from it, and
  so do the berry trees (the Berries only), the Berry Blender, the PC's item storage (deposit how many) and
  a shop's selling (how many, what it comes to). On Emerald the Battle Pyramid's bag is ours too (its own
  items as one page). The PC mailbox's "give to a Pokémon" chooses in the new Pokémon menu.
- **Teachy TV** (FireRed / LeafGreen) shows its lessons on the new screens: the Register and TMs lessons in
  the Bag (the TM Case's lesson on its TM page, its words in the bubble), the catching and status lessons'
  Poké Dude choosing from the Bag and using an item from the Pokémon menu, and the Old Man's catching lesson
  in Viridian City the same way. Used from the Bag, Teachy TV opens over the field and the Bag comes back
  when it's switched off.
- **The Pokédex's search:** the magnifier by the dex's switch (or Up from the grid's top row) opens a
  keyboard. Type a name or a number and the dex goes to the closest match as you type: the first name that
  starts that way, then one that contains it, then the nearest spelling ("Pikachi" finds Pikachu).
  Pokémon you haven't seen aren't found by name.
- **The 3D map at night:** windows lit, a lamp over each door (red at a Pokémon Center, blue at a Mart),
  lamps along the towns' and cities' streets, a glow over Mt. Chimney's and Mt. Ember's craters, a
  harbour ship's portholes, and spotlights shining up Mossdeep's rocket. Now and then an aurora's curtains, and shooting stars.
- **A meteor over Hoenn** (Ruby, Sapphire and Emerald): once you've entered the Hall of Fame and Rayquaza
  waits at the top of the Sky Pillar, a meteor comes burning down at the tower in the 3D map's sky, day and
  night, until Rayquaza is beaten or caught.

### Changed
- Talking to a shop clerk on FireRed, LeafGreen, Ruby, Sapphire and Emerald opens the shop straight away, as the
  Pokémon Center's nurse does: no greeting before it and no "Please come again" after.
- Every shop counter (all eleven games) fades to black from the field and up into the shop, and back the same
  way when you leave.
- The summary is titled "Pokémon Info", with pictures of the Pokémon's type (flames, drops, bolts, leaves ...)
  drifting behind it.
- The Bag has its pocket's pictures drifting behind it and a large one in the corner of the item's card; the chosen row
  is outlined as on the summary's Forget Move.
- The team's numbers, the Move Tutor's Able / Not able and the battle's In Battle are larger, with a check, a
  cross or a dot.
- Selling asks with a card of its own: the item, the price each, how many, the total and your money after.
- The game's words in a bubble shrink for a long page and keep clear of the continue arrow (Teachy TV's
  lessons).
- The Pokémon menu is titled "Party". Each card shows its types as badges and an EXP bar under its HP, over
  a large Poké Ball in the chosen Pokémon's colours. The lead's card
  has a crown by its picture, its types by name, the EXP to its next level, and its ability, nature and
  held item.
- In a battle beside a partner (Steven at Mossdeep, the Battle Tower's multi battles), the partner's Pokémon
  carry their trainer's name and are faded on the Party screen, with no Shift to choose for them.

### Fixed
- The 3D map's stars at night are scattered over the sky, no longer lined up in a dotted row.
- After a battle, FireRed / LeafGreen's Berry Pouch opened in the field no longer acts as if the battle were
  still on.
- The 3D map's edge is clean: the sea, then the soil, then the stone, without thin blue and brown stripes
  fighting along it.
- The News's Rookie Watch on Red, Blue, Yellow, Gold, Silver and Crystal showed "?" for your name, your
  team and the trainer you beat; a trainer's name no longer comes out twice ("Falkner Falkner"), and a Gym's
  report names the town you won it in (it named where you last saved, or "?").
- A notification's banner no longer stays over the START menu, a summary, the Bag or a message opened while
  it was showing: it waits, and slides in again (without its sound twice) once you're back in the field.

## [0.17.3] - 2026-11-18

### Fixed
- Emerald: in Rustboro, when the Devon scientist adds Match Call and asks you to pick the POKéNAV from the
  START menu to call Mr. Stone, the menu is the game's own again. WOOBPAD had taken the POKéNAV's place, so
  the scene never went on and the story stopped there.

## [0.17.2] - 2026-11-17

### Added
- Slateport's market stalls are stalls: the sky for the time of day over the sea, the beach in front,
  and the vendor under a blue and white market tent behind a table with their goods set out on it and a
  cash box.

### Changed
- The News's anchor reads the day's swarms, outbreaks and R-Bay auctions calmly, her everyday way.

### Fixed
- Rookie Watch's week says what the week really was: a quiet start when no trainers are beaten and no
  Pokémon caught yet, a steady or busy week as they add up, and only a big week has the whole region
  talking. One of anything is said as one.

## [0.17.1] - 2026-11-17

### Changed
- The Pokémon Center looks like Emerald's own: an orange wall of slats with the big rounded window
  behind the nurse, and her counter an open rectangle round her, its back against the wall. The
  healing machine stands on it on her right, and her PC is on its desk beside her, turned to her. Big
  Poké Balls on the counter's front corners face out to them, and just past its ends are the magazine
  rack and the PC you use. The counter is cream on top with the white pad in front of her and white
  below. The machine's close-up has the same wall and counter. The sign and the shelves are gone.
- The nurse walks to the machine and back more calmly: slower steps, a lighter lift.
- Talking to the nurse fades from the field to black and up to her counter, and back out to the field
  when you're done.

### Fixed
- Oak's PC on Gold, Silver and Crystal shows Prof. Oak's rating again (it came up empty since the game's
  0.4.6 update).

## [0.17.0] - 2026-11-16

### Added
- **The Pokémon Center.** Talking to the nurse opens a close-up of her behind her counter, in the
  style of the latest games: her words typed out in a frosted glass box along the bottom, and a
  choice in navy glass beside her (heal, or "I'm all good"). To heal, she walks off to the machine as
  the screen fades. The machine sits on the counter against the brick wall: a ball goes onto the tray
  for each Pokémon, the tray slides in, and the machine glows with the game's own jingle while their
  health fills back up. Then she walks back, tells you how your team is doing and asks if there's
  anything else. The scene is lit, with soft light, shadows and glowing lights; a lit Pokémon Center
  sign is on her counter and the shelves behind her hold Potions, Revives, Ethers and Poké Balls.
  Everything the game's nurse does still happens: the "used a Pokémon Center" count, Pokérus
  explained once (Ruby, Sapphire, Emerald; on Gold, Silver and Crystal with Prof. Elm's call after),
  Emerald's Gold Card greeting, Crystal's Pokécom Center welcome, and on Red, Blue and Yellow where
  you return after a loss. Yellow's Pikachu waits beside the machine. On every game; the Pokémon
  Center option turns it off. The nurse's sprite is by InnerMobius.

## [0.16.0] - 2026-11-16

### Added
- **Limited prizes in Rocket Slots' Prize Corner.** Four prizes at the top of the list change at
  midnight, the same all day for your save: a sought-after Pokémon (Bagon, Beldum, Larvitar, Lapras,
  the starters and more) and a held item (Leftovers, Lucky Egg, Choice Band and more), once each a day;
  a Pokémon from the 10th Anniversary distribution, as it was given out (OT 10 ANIV, level 70, its
  event moves and item); and a special. A special is an event ticket that works at the harbor like the
  real distribution (the Eon Ticket on Ruby, Sapphire and Emerald, the Mystic and Aurora Tickets on
  FireRed, LeafGreen and Emerald, the Old Sea Map on Emerald), or an event Pokémon as it was given
  out: Aura Mew, Mystery Mew, Space Center Deoxys or Doel Deoxys, met in a fateful encounter. Event
  Pokémon and tickets can each be claimed once per save. On the Game Boy games the limited prizes
  are a Pokémon and an item.
- **The News follows FireRed and LeafGreen's story.** Each step is breaking news with a notification
  the moment the game reaches it: the Pokédex from Professor Oak, Team Rocket's fossil dig at Mt.
  Moon, the Cerulean burglar, Bill's mix-up, the S.S. Anne's captain, the Rocket Hideout under the
  Game Corner, Mr. Fuji rescued from Pokémon Tower, Snorlax woken on Route 12, Silph Co. liberated,
  Team Rocket disbanded after Viridian's Gym, the new Champion, and on the Sevii Islands the Ruby
  found on Mt. Ember, Team Rocket's warehouse raided, the Sapphire won back and Celio's machine
  running. While Raikou, Entei or Suicune roams, the News says which route it was last seen on.
- **The News follows Ruby, Sapphire and Emerald's story.** Each step is breaking news with a
  notification the moment the game reaches it: Team Magma or Team Aqua stopped at Mt. Chimney and
  driven out of the Weather Institute, Mt. Pyre's orbs stolen, the submarine taken, Groudon woken
  under Jagged Pass and the Space Center saved (Emerald), the legend awakened in the Seafloor Cavern,
  Groudon and Kyogre clashing over Sootopolis, the Cave of Origin, Rayquaza woken at Sky Pillar and
  the clash ended, the new Champion, Latias or Latios sighted, the Battle Frontier (Emerald) and the
  Battle Tower (Ruby and Sapphire). While the legend is loose, the drought, the downpour or
  Emerald's swings between the two lead the News, and while Latias or Latios roams the News says
  which route it was last seen on. A save that already had a step keeps it without a
  notification.
- **A battle with a legendary Pokémon gets its own report** on every game: where, its level, the
  play-by-play, and how it ended (caught, with the Ball and how many throws it took, knocked out,
  got away, or your team beaten).

### Changed
- Rocket Slots' prizes are written in ordinary capitals ("PP Up", "TM24 Thunderbolt").

### Fixed
- On Ruby, Sapphire and Emerald, the News's Gym reports now count the Badge won.

## [0.15.0] - 2026-11-16

### Added
- **The real shops.** Every shop counter opens the Mart full screen with that shop's own goods, at the
  game's prices and by its rules, on every game: Poké Marts, every department store floor (Celadon,
  Goldenrod, Lilycove), herb shops, Cianwood's pharmacy, souvenir shops, Lilycove's and Fortree's
  decorations (bought into your PC) and the Underground's bargain stall (one of each). Each is dressed
  for its place and what it sells (a TM floor violet, the drugstore mint, the herb shop green on wood,
  the bargain stall neon), with its own clerk behind the counter. The mod option Real Shops turns it
  off.
- **Gold, Silver and Crystal's Pokégear, taken over** as the PokéNav was on Ruby, Sapphire and
  Emerald: WoobPad takes its place in the START menu, and its apps do the Pokégear's jobs.
  - **Radio:** a new app. The dial finds the stations the game has here and now, the shows are the
    game's own, word for word, and so is the music. Leave it playing and it stays the map's music, as
    in the game: the Pokémon March brings more wild Pokémon, the Lullaby fewer, the Poké Flute wakes
    Snorlax. The wall radios play here too. Each station has its own artwork, and the Pokémon Oak or
    the Pokédex Show is talking about appears on it; the show runs as a live transcript, with preset
    buttons for every station on the air and a tuner across the bottom.
  - **Phone:** your Pokégear's phone book in the Phone app, and calls that are the game's own (its
    words, rematches and gifts), shown as chat bubbles.
  - **Map:** Fly from the party menu, the walls' Town Map and the Map app's Fly open the 3D map.
  - The mod option Pokégear turns it off.

### Changed
- **TMs and HMs on Red, Blue, Yellow, Gold, Silver and Crystal** show the move they teach in every list
  (TM41 Thunderpunch) and what it does: the move's description on Gold, Silver and Crystal, its type,
  power, accuracy and PP on Red, Blue and Yellow.
- **PkMn** is drawn as the Game Boy games' small staggered letters, as in Oak's PkMn Talk.
- **The Pokédex's forms open their own pages** (with WoobleDex): pick a form on the Forms tab for its
  types, base stats, abilities, moves and where it's found in the wild (with WoobleSpawns), by the same
  seen and caught rules as any Pokémon; B goes back to the base form. Regional forms of the original
  Pokémon (Alolan Meowth, Galarian Zigzagoon ...) get a Forms tab too.

## [0.14.0] - 2026-11-15

### Added
- **Text size.** Settings > Display, or the mod option Text Size: Normal, Large (115%) or Larger
  (130%), for the text in every app, the desktop, WoobPad and notifications. Words that would run out
  of their space get a little smaller to stay in it, and rows grow where the text needs the room.
- **R-Bay: an ended auction's recap.** In My Bids, A on an ended auction (or a second tap) tells it
  again, as eBay does: a note that the auction is over, the Pokémon (its picture, tier, level, types,
  IVs), the winning bid and when it ended, who won it, your maximum, what you paid or got back, where
  the Pokémon went, how many bid and the last bids. A win or loss notification opens straight to it.
  Auctions that ended before this version show what was kept (no winner's name or bid history).
- **Boxes: its own Summary.** Summary opens a page in the Boxes window in place of the game's screen,
  in the Pokédex's glass: the Pokémon animated (a shiny in its colours) with its number, level,
  gender, types and markings; HP and status, EXP to the next level, item, friendship; then Info (OT,
  ID No., nature and the stats it changes, ability, Poké Ball, where it was met, Pokérus, Ribbons),
  Stats (each stat with its IV and EV, the EVs on a radar, their total out of 510) and Moves (type and
  PP; a move's power, accuracy, category and words; on Ruby, Sapphire and Emerald its contest type,
  appeal and jam). Up and Down go through the party or the box, and a party Pokémon's moves reorder
  as in the game. Galar Rising's Dynamax Level and G-Max Factor show while it's on. The Game Boy
  games show their DVs and Stat Exp.

### Changed
- **Boxes is frosted glass, like the Pokédex:** lights in the shown Pokémon's type colours drift
  behind glass panes; the cursor glides between cells, a box's Pokémon slide in from the side you
  turn to, the party and the box rise in as it opens, the modes' switch slides, the preview's picture
  pops up for each Pokémon, and menus pop in.
- **Every window in frosted glass, like the Pokédex,** with soft lights drifting behind glass panes,
  sliding switches, gliding highlights, and cards and rows that rise in:
  - **Ribbons:** a glass display case; the chosen Pokémon animated on a pane of its type's colour, its
    Ribbons rising into the case, the chosen Ribbon's words sliding in under the spotlight.
  - **Hall of Fame:** the chosen Pokémon large and animated with its types; the team's six cards
    rising in as you change team. Tap the picture to hear its cry.
  - **Condition:** the chosen Pokémon's picture on the chart, numbers counting up at each corner, a
    sheen bar that fills, the Pokéblock case popping up.
  - **Settings:** a glass sidebar and cards, sliding switches, settings sliding in, wallpapers popping
    in under a gliding cursor. The PokéNav section shows only on Ruby, Sapphire and Emerald.
  - **App Store:** cards in each app's colour, app pages sliding in, GET and OPEN popping as apps
    come and go.
  - **Mail:** lights in the letter's stationery colours, Inbox | Held on a sliding switch, the
    highlight gliding down the letters, the open letter rising onto a glass tray with its lines after
    it, and the Pokémon to give it to on a glass sheet.
  - **Items:** lights in the pocket's colour, the Bag's pockets on a sliding switch, the PC's room as a
    bar, the chosen item's card popping up, How Many and the menu as sheets over the window.
  - **Decorate:** each category in its own colour, the pieces rising in with a ring gliding between
    them, the chosen piece popping up in its showroom.
  - **GTS:** lights in the shown Pokémon's types, the chosen Pokémon popping up animated on a pane of
    its colour, the search and the reveal fading and springing in.
  - **Errands:** job cards rising in, Pokémon popping into the team, a strength bar, and each team's
    ring filling with a sweeping second hand.
  - **Challenges:** goals rising in, bars and the ring of claimed goals filling, a claimed goal popping
    with a gold glow.
  - **Phone:** contacts lit in their own colours, pictures popping up on their cards, a ★ that pops,
    and calls as glass chat bubbles that pop up and grow as the words are typed.
  - **R-Bay:** dark smoked glass over drifting Rocket-red lights tinted by the Pokémon you're looking at.
  - **Slots:** frosted panes over casino lights that turn gold and pink during free spins, the reels in
    a glass bezel.
  - **Mart, Bank and News:** the Mart's shop lights behind frosted panes and a sliding Buy | Sell; the
    Bank's mint and gold lights and a deep-green glass card; the News studio's lights turning to each
    story's colour, the anchor's shot framed in glass, a glass ticker.
- **News: Rookie Watch reads like the news.** Every story about you is the desk's report, with your
  name: "Our field teams report RED has finished 3 of this week's 5 challenges!" Your week, your
  catches, hatches, evolutions, GTS trades, teams out on errands and the week's challenges, in every
  language.

### Fixed
- **♀ and ♂ show in names.** R-Bay and the GTS wrote Nidoran as "NIDORAN" and a box (the font has no
  sign for either); every window now draws the sign, in lists, cards, notifications and messages.

## [0.13.0] - 2026-11-15

### Added
- **Pokédex: where to find the ones you haven't seen.** Choosing a Pokémon you haven't met yet shows
  where it lives in the wild, its levels and chances, under its silhouette; its name and the rest stay
  hidden until you see it.
- **WoobleSpawns in the Pokédex:** with WoobleSpawns on, the Where tab lists where its wild Pokémon
  really are, on every game: each place a Pokémon turns up in grass, surfing or on a rod it changes, its
  levels and its chance (Complete mode's shares too), "Day" or "Night" where its Time of Day Spawns keeps
  one to then, and "Rare" where a legendary waits. The Old Rod and Rock Smash stay the game's own.

### Fixed
- **The Pokédex's page no longer flashes** on a Pokémon you've seen or caught while WoobleSpritePack
  is on: everything under the picture went blank for a frame each time the pack made its next
  animation frame (8 times a second). The same one-frame blank could happen elsewhere the first time
  a Pokémon's picture or icon was drawn.

## [0.12.0] - 2026-11-14

### Added
- **Red, Blue, Yellow, Gold, Silver and Crystal:** WoobOS on the Game Boy games. The Pokémon Center's
  PC and the bedroom's open the desktop (on Red, Blue and Yellow, the "Which PC?" menu too), and
  WoobPad is in the START menu. Boxes, Items, Mail (Gold, Silver and Crystal), the Pokédex, the Hall
  of Fame, Oak's PC, Settings, the App Store, the Mart, the Bank, R-Bay, Slots, the GTS, Errands,
  Challenges and the News, each with that game's own Pokémon, items, moves and types.
- **The Map on the Game Boy games:** Kanto in 3D on Red, Blue and Yellow, Johto and Kanto on Gold,
  Silver and Crystal, built from the game's own towns and routes, their buildings, trees, cliffs and
  water, in the game's own colours on Gold, Silver and Crystal.
- **Pokédex: Forms.** A Pokémon with alternate forms (WoobleDex's) has a fourth tab: every form
  with its picture and name, the usual one first, a Poké Ball under each one caught, a silhouette
  for those not yet seen.
- **WoobleSpritePack on the Game Boy games:** its party icons in every window (Boxes, the
  Pokédex, R-Bay, the GTS and the rest), its pictures in the windows and its animation in the
  Pokédex.
- **Phone and Decorate (Gold, Silver and Crystal):** the Pokégear's phone, straight to your
  contacts; the bedroom's decorations from the bedroom PC's desktop, the room changing when the PC
  turns off.

## [0.11.1] - 2026-11-14

### Fixed
- **Pokédex with WoobleSpritePack:** the picture plays the pack's animation instead of holding its
  first frame.

## [0.11.0] - 2026-11-14

### Added
- **Pokédex:** a modern, split-screen Pokédex in place of the game's, from the START menu and as an
  app on the PC and WoobPad. A grid of every Pokémon (number, icon, name; silhouettes until seen, a
  Poké Ball once caught, each tinted by its type) beside the chosen one's page: its picture
  (Emerald's own animation, a breathing idle elsewhere) on glass tinted its type's colour, name,
  category, types, height and weight, gender ratio, description, its base stats as a radar and as
  bars, its abilities, and Moves (level, TM/HM, egg, tutor), Where (every wild
  place, method, levels and chance) and Info (evolutions, egg groups, hatch steps, catch rate, base
  Exp., growth, EV yield, held items, base friendship). The regional dex, and the National one once
  it's unlocked (SELECT). START opens the game's own; Settings > Gameplay can keep the game's, and
  the mod's **Pokédex** option (on by default) turns it off altogether: the game's own Pokédex and
  no app.
  Frosted-glass panels over a backdrop of soft lights drifting in the chosen Pokémon's type colours.
  Animated throughout: the grid rises in, the highlight glides between Pokémon, lists scroll
  smoothly, switches slide, the page settles in card by card as the backdrop's colour turns and
  the picture pops up, the radar morphs and its numbers count, the gender bar fills, rows fade in,
  and on WoobPad held upright the page slides in over the grid.
  With WoobleDex, all its Pokémon, their types, moves, abilities and forms, Gigantamax, and its
  Register Owned.

### Changed
- **Condition:** frosted glass, as in the Pokédex: the list, the buttons and the switches are glass
  panes over soft lights in the colours of the chosen Pokémon's best conditions (the searched
  condition's first), turning as you move; the chart sits on smoked glass and the Pokéblock case
  is a thick pane. The Party / Search switch slides.

## [0.10.4] - 2026-11-12

### Fixed
- **3D map on Android:** the map's shader still failed on Android's graphics (the map drawn as coarse
  squares, the problem card saying why): it compiles there now, the tiles' art and all, in 3D and
  on the flat map.

## [0.10.3] - 2026-11-11

### Fixed
- **3D map:** a map kept from an earlier session that can't be read back on a device is built again
  there and then, the loading bar meanwhile, instead of the map left as coarse squares.

### Added
- **3D map:** when the map can't be drawn as it should on a device, a card at the top of the map says
  why for a few seconds, in the device's own words, so it can be reported.

## [0.10.2] - 2026-11-11

### Fixed
- **3D map on Android:** the map stopped partway through loading and showed coarse squares instead
  of the map, in 3D and flat (the tiles' art made its shader one the phone's GPU wouldn't take).
  Where a GPU still won't take the art, the map is drawn in 3D without it, and the flat map no
  longer depends on the 3D one at all.

## [0.10.1] - 2026-11-11

### Added
- **3D map:** the region's map is kept once it's built, so from the next time you play it's ready
  moments after you start instead of being built again (it's built afresh after an update, or when
  your game's maps change). Opened while it's still being built or read back, the Map shows a
  loading bar instead of pausing, the first time with a word on why.

### Changed
- **3D map:** zoomed in, the ground, the forests' tops and the buildings' roofs and fronts show the
  game's own tile art at full size, sharp, in 3D and on the flat map; further out it blends back into
  the tiles' colours, so nothing shimmers as the camera moves. The flat map shows the region built to
  scale rather than the Town Map's picture. The mouse wheel and a pinch zoom in a little closer than
  the close-up.
- **3D map:** Pokémon Centers, Marts, houses and the rest stand with their whole front wall (the door,
  the windows, the sign) up their face and their roof on top, a little taller, instead of the roof's
  top row left flat on the ground behind them and the wall's top row on their roof.

### Fixed
- **3D map:** buildings that stood flat on the ground: a house built against its neighbour (Mauville's
  beside the Mart, Lavaridge's beside the Herb Shop), Stern's Shipyard, the Cycling Road's gatehouses
  and the Winstrates' house.

## [0.10.0] - 2026-11-11

### Added
- **3D map (Ruby, Sapphire, Emerald):** Hoenn built to scale from the game's own maps instead of the
  Town Map. Every outdoor map sits where it joins its neighbours (Petalburg Woods in Route 104,
  Sootopolis in its crater, Mt. Pyre, Sky Pillar and the Safari Zone where their doors lead), each
  tile in its own colours, the gaps between routes filled with the forest, rock or sea the game shows
  past their edges. Forests are rounded canopies; mountains rise in terraces read from the game's cliff
  art, highest at Mt. Chimney's summit; lakes up in the mountains sit at their own level and the sea
  stays off the land. Every building stands on its door's footprint with its own roof and front-wall
  art, Gyms taller than houses, a building with two doors drawn once; bridges and Pacifidlog's logs
  are decks over the water. Landmarks:
  Sky Pillar, Mt. Chimney's crater, Lilycove's Department Store, the ships at the
  harbours, Mossdeep's rocket, the Weather Institute's dish, the Contest Hall's dome, Mirage Tower, the
  Abandoned Ship, the Pokémon League, the Battle Tower, Fortree's houses in the trees, the caves'
  mouths. The weather sits over each map's real spot and the player's mark where they really stand.
  The map is built in the background a few milliseconds a frame shortly after play starts, so it
  opens at once.
- **3D map (FireRed, LeafGreen):** Kanto and the Sevii Islands built to scale from the game's own maps
  the same way, each of the Town Map's four pictures its own model. Kanto's routes and towns sit where
  they join (Viridian Forest, the Safari Zone and Saffron City through their gatehouses), the land
  between them the forest and the mountain ranges the game shows past their edges, the ranges round Mt.
  Moon and Rock Tunnel rising in terraces; the towns stay flat and the ledges are hops, not steps.
  Bridges such as Nugget Bridge and Bond Bridge are decks over the water. Landmarks: Silph Co. towering
  over Saffron, the Pokémon Tower, Celadon's Department Store, the S.S. Anne at Vermilion's dock, the
  Pokémon League on Indigo Plateau, a ship at each Sevii harbour, the Trainer Tower and Mt. Ember, the
  islands' highest peak, its crater smoking. The islands sit where the game's map puts them, and where
  a map stops partway across an island's mountain or forest, the land carries on and rounds off into
  the sea. The region you're in is built in the background, like Hoenn's.
- **News:** the anchor reacts to the stories she reads. She cheers with a fist pump for a Gym won, a
  clean sweep, a first for the Pokédex, a hatch, an evolution or the week's challenges all done, and
  puts her hands on her head for breaking news (a swarm, an outbreak, a storm), a shiny, or a shiny
  or legendary Pokémon up on R-Bay. Each reaction comes on as the story cuts in, stays while she
  talks, holds a moment once the words are all there, then she settles back.

## [0.9.3] - 2026-11-11

### Added
- **3D map:** a close-up zoom. A steps on past the nearest zoom to a low, close shot of the town or
  place under the cursor, framed in the open view above its card; a tap on the chosen place zooms in
  to it too.

### Fixed
- **Phone, Condition and Ribbons:** a list scrolled with the wheel or a drag no longer empties; it
  scrolls smoothly, the rows at its edges cut cleanly.
- **Challenges:** the week's bonus card lines its chest, words, reward and Claim button up across its
  middle, and a goal's count (such as 1500 / 1500) stays on one line.

## [0.9.2] - 2026-11-11

### Added
- **News:** Rookie Watch, sports-style coverage of you as a rookie on the rise, newest first: your
  latest Gym (the score, the turns and a play-by-play of every knockout, turn by turn, to the
  finishing blow), your last two trainers beaten (the score, where, both teams and the finisher), your
  latest catch as a signing (where, the level, the Ball) and your week. A story longer than its panel
  follows the words as they type, then scrolls with Up / Down, a drag or the wheel.

### Changed
- **News:** trainers beaten and new Badges are told in the Gym's and the matches' stories rather
  than as one-line moments.

### Fixed
- **Slots:** the reels no longer stutter the first time two Bonus land and the notes climb, nor the
  first time a win's fanfare plays: the machine's sounds are ready as it opens.

## [0.9.1] - 2026-11-11

### Added
- **Settings > Notifications:** a switch for each app that sends notifications (R-Bay, the GTS, the
  Phone on Emerald, the Bank, Errands, Challenges and the News), with the banners switch and R-Bay's
  ending-soon alert alongside. An app switched off sends nothing, not even to the list.

## [0.9.0] - 2026-11-11

### Added
- **Weather on the 3D map (Ruby, Sapphire, Emerald):** each place's everyday weather where the game
  puts it, quieter than the legendary storms: rain clouds and rain, a thunderstorm, falling ash, a
  dust haze over the desert, fog, shade and a few clouds. Route 119's and Route 123's change with the
  game's daily weather. A place's card names its weather.

### Fixed
- **The 3D map's roofs** no longer flicker against their buildings: the Gym's top and the houses',
  Centers' and Marts' eaves.

## [0.8.0] - 2026-11-11

### Added
- **Bank:** a savings account beside your wallet. Money that a full wallet (₽999,999) can't hold goes
  into the bank, up to ₽999,999,999, instead of being lost. Deposit, withdraw, and earn a little
  interest each day.
- **Errands:** send teams of up to three Pokémon on real-time jobs (one, four or eight hours). They
  come back with money, an item and EXP; a team whose types and levels suit the job earns more.
- **Challenges:** five goals a week from real play (battles, catches, Eggs, evolutions, steps,
  places and more), each paying money or items, with a bonus for all five.
- **News:** the day's stories read by the WoobOS News anchor in a TV close-up, talking as the words
  type out: a real daily swarm (one species all over one route), the region's events, R-Bay's
  hottest auction, and what you've done since you last watched.
- **Settings > Gameplay:** daily swarms on or off.

### Changed
- **The Mart** is a shopfront: your game's own Mart clerk behind the counter under a striped awning,
  talking in a speech bubble (a greeting, a word on each purchase and sale, why not when you can't,
  what your latest Badge brought, a tip now and then). Tabs along the list, the chosen item on a lit
  stand, coins flying into and out of the till, and a NEW tag on what a Badge added.
- **The notifications drawer** (PC and WoobPad) follows your finger down from the top of the screen
  over frosted glass, the screen blurred behind it, with the time at its top. Swipe a notification
  left or right to clear it, or Clear to clear them all; push it back up by its handle. Pulling it
  down works on the PC too.
- **The Phone (Emerald):** every contact has a picture. Mom, Scott and Mr. Stone have original
  sprites by Wooble, and Prof. Birch appears as the game's opening shows him.
- **Phone calls (Emerald)** read like a chat: the caller's picture, name and a running timer in a
  header, their words in message bubbles that type themselves out after a "…" bubble (A shows the
  rest at once), a waveform while they talk, and a round red button to hang up.

## [0.7.3] - 2026-11-10

### Fixed
- **Scrolling lists by finger, mouse drag or wheel** stays where you put it, instead of snapping back to
  the chosen row: R-Bay, the Mart, Items, Mail, Slots' prizes, the Phone, Condition and Ribbons.

## [0.7.2] - 2026-11-09

### Fixed
- **Kanto Gear apps on Android's second screen** (Ayn Thor and the like) no longer come out smeared,
  and fill the screen from top to bottom.

## [0.7.1] - 2026-11-09

### Changed
- **Slots:** more free spins: 12, 18 or 30 for three, four or five Bonus coins (was 10, 15 or 25). The
  machine pays back about 96%, up from about 91%.

## [0.7.0] - 2026-11-09

### Added
- **Kanto Gear apps:** Slots, R-Bay and the GTS are in its Silph Store, each opening from its own tile
  and staying on the Gear's second screen with the game still running. They wait while the game is in
  a battle, a menu or a conversation.
- **App Store:** add or remove R-Bay, Slots, the GTS, the Mart, PC Games and any app another mod adds.
  A removed app leaves the home screen and WoobPad, keeps what it saved, and returns to its old
  place when you get it back. The game's PC and PokéNav apps always stay.
- **App icons for other mods:** 33 pictures to choose from (a controller, a flame, a Poké Ball, a
  Pokédollar sign and more), on a tile in any colour. `exports.apps.icons()` lists them; DEVELOPMENT.md
  shows how to add an app.

### Changed
- **`exports.apps.register`** refuses an icon that isn't in the set or a colour that isn't 0..255,
  and says why in its result and the log, instead of showing a blank tile.

## [0.6.0] - 2026-11-09

### Changed
- **Slots is a five-reel video slot:** a new look (a dark stage, wide reels, a pay ladder, a round
  SPIN button, a BALANCE / WIN / BET bar, full-window big wins), 1 / 5 / 10 / 20 lines, and three,
  four or five of a kind from the left. The return stays about 91%.
- **The 3D map's clouds** are rounded and lit: bright tops, shaded flat bases, tinted by dusk and
  night, and they grow in and fade out at the map's edges.
- **The PokéNav's Hoenn Map, Ribbons and Condition search** open WoobOS's apps.
- **WoobPad's START row** sits under BAG before you have the PokéNav (and on FireRed / LeafGreen),
  instead of at the bottom.
- **Decorate** is a WoobOS window: a catalogue of your decorations by category, with Put Away and
  Toss in it. Placing a doll or cushion still uses the game's cursor in your room, and brings you
  back to the catalogue.

### Added
- **Legendary storms on the 3D map** (Emerald): once the Weather Institute has told you where the
  abnormal weather is, a rainstorm hangs over Kyogre's route or a sandstorm over Groudon's. It follows
  each new report and clears when that Pokémon is caught or knocked out.
- **Ribbons app** (Ruby / Sapphire / Emerald): every Pokémon with Ribbons, what each one is for.
- **Hall of Fame app:** your champion teams as a trophy case, on the desktop and WoobPad.
- **Oak's PC app** (FireRed / LeafGreen): the Kanto Pokédex's counts and Oak's rating, also on WoobPad.
- **PC Games app:** with the PC Games mod installed, its games fill the screen of the desktop and
  WoobPad, at a whole-pixel size.
- **Slots:** Ditto is wild; Bonus coins pay anywhere and give 10, 15 or 25 free spins with wins
  tripled; Auto (SELECT).

### Removed
- **Slots:** the lever, and Pikachu paying on the first reels alone.
- **WoobPad's PokéNav app:** the Map, Phone, Condition and Ribbons apps do its jobs.

## [0.5.3] - 2026-11-07

### Added
- **Shinies sparkle in Boxes:** a gold sparkle on a shiny's icon in the box grid, in the party and
  while it's carried (the game's icons have no shiny colours).

## [0.5.2] - 2026-11-07

### Changed
- **WoobPad takes the PokéNav's START row** (Ruby / Sapphire / Emerald): the PokéNav is an app on
  the pad instead, the game's own (Ribbons and the rest; Match Call and Condition open ours); the
  pad comes back when it closes.

## [0.5.1] - 2026-11-07

### Added
- **Options:** Map: Invert X and Map: Invert Y, for the 3D map's camera (the right stick and a
  drag).

### Changed
- **About** is only in the W menu now (top left), no longer an app on the home screen.

### Fixed
- **Phone:** its icon is a handset; the favourites' star is a star; a contact's Call and ★ only
  show the controller's ring once its card is open.

## [0.5.0] - 2026-11-07

### Changed
- **WoobPad** in place of WoobWatch: the PC as a tablet from the START menu (WOOBPAD), with a big
  touch screen. The PC's own home screen, dock, menu bar and app windows, at the PC's size, over the
  game; no boot. Notifications: pull down from the top, or the W menu's Notifications (the PC's
  W menu has it too). B on the home screen puts it away.

### Added
- **The 3D map:** a free cursor (the D-pad moves it over the land; let go near a town or a
  landmark and it glides onto it; routes get their card too), the right stick turns and tilts the
  camera, and a flat map (SELECT or the 2D / 3D button: the game's own Town Map picture, north up).
- **Phone** (Ruby / Sapphire / Emerald): the PokéNav's contacts as a phone, with Favourites,
  Recents and Contacts tabs, a Rematch filter, and cards with pictures and profiles. Emerald's calls
  are the game's own (its words, rematch requests); the field's calls ring as a notification and
  land in Recents. Ruby / Sapphire: Trainer's Eyes' Trainers and their rematches.
- **Condition** (Ruby / Sapphire / Emerald): the contest conditions as a radar chart (sheen,
  nature, ribbons), Search across the party and boxes, Compare, and feeding Pokéblocks with the
  game's rules.
- **The PokéNav:** Match Call (Trainer's Eyes) and Condition open the Phone and Condition; B goes
  back to the PokéNav. Settings > PokéNav keeps its own screens.

## [0.4.0] - 2026-11-07

### Added
- **A 3D Town Map:** the Town Map, the wall maps and the Fly map show the region as a 3D model
  made from the game's own Town Map: hills, forests, the sea, the routes, towns of little houses
  (Pokémon Centers, Marts, Gyms) and mountains, with waves, drifting clouds and day, dusk and night
  from the device's clock. A beacon shows where you are; the D-pad hops between places, each
  with a card (visited, Center, Mart, the Gym and its badge); Fly flies there. L / R turn, A
  zooms, a drag turns and tilts, a pinch or the wheel zooms. The Sevii Islands on FireRed /
  LeafGreen (SELECT). START opens the game's own map.
- **Map app:** the same 3D map on the desktop and WoobWatch. On the watch, outdoors, it flies you
  to a visited town (a Pokémon that knows Fly and the badge needed).
- **Settings > Map:** the 3D Town Map on or off.
- **The 3D map's towns:** each its own. A village's few houses, a city's taller blocks; roofs in
  the town's colour; the places they're known for (Oak's lab, Pewter's museum, the Pokémon Tower,
  Silph Co., the S.S. Anne, the League, Devon's tower, Mauville's dome, Mossdeep's rocket,
  Fortree's tree houses, Pacifidlog on the water …); a Gym's band in its badge's colour.
- **The 3D map's look:** frosted glass under its cards, buttons and hints, and a compass (tap it:
  north up).

## [0.3.2] - 2026-11-06

### Added
- **Shiny Pokémon on R-Bay and the GTS:** about one in ten auctions, GTS listings, Wonder Trades
  and deposit answers is shiny, with a gold Shiny badge and its shiny colours. A shiny auction is
  worth far more, draws more and keener bidders and is almost always the Hot Auction; what you
  win or receive is that shiny.

### Fixed
- **R-Bay and the GTS:** the Pokémon's pictures show their normal colours. They showed the shiny
  ones (a species with no Pokémon behind it read as shiny), while what you got was normal. A
  Pokémon that really is shiny (yours in the GTS's picker, the one Wonder Trade brings) shows as
  shiny.

## [0.3.1] - 2026-11-06

### Added
- **Settings > Watch:** the ending-soon alert: 5, 10, 15 or 30 minutes before an auction ends.

### Changed
- **WoobWatch:** the face shows the wallpaper chosen in Settings. A swipe down opens the
  notifications, a swipe up goes back to the face.
- **WoobWatch:** the apps are drawn at a watch's size: half as large again as on the PC, with
  fewer, bigger rows, text and buttons, on the windows' light grey. The GTS's Wonder Trade card and
  R-Bay keep only what fits (R-Bay's Hot Auction stays one SELECT away).

## [0.3.0] - 2026-11-06

### Added
- **WoobWatch:** the PC's apps on a smartwatch, from a WATCH row in the START menu, anywhere you
  can open it. A face with the time, your money, your party and tiles for R-Bay, the GTS, Slots
  and the Mart; the apps in a honeycomb (L / R turn the crown); Boxes, Items, Mail, GTS, Mart,
  R-Bay, Slots and Settings all on the watch.
- **Notifications:** outbid on R-Bay, an auction with ten minutes left, won or lost, a GTS
  deposit traded. A banner over the game while you're free to move (tap it to open that app on
  the watch), over the PC's or the watch's screen while one is open, and a list on the watch.
- **Settings > Watch:** the START menu's row and the banners, each on or off.

### Changed
- R-Bay and the GTS settle while you play, not only while the PC is open.

### Fixed
- **R-Bay:** outbid, your money comes back at once (it was held until the auction ended), and
  the rival's answer shows as the new top bid.
- **R-Bay:** on a phone (and the watch), the Hot Auction's price sits at the right under its tag,
  clear of the tier badge.

## [0.2.3] - 2026-11-02

### Fixed
- **Items:** sorting works on the Bag too. START (or the Sort button on the Bag's side) sorts the
  pocket by name or by type; the TM Case and the Berries keep the game's own order.
- **Boxes:** Swap mode swaps. A Pokémon put down on another trades places with it (party or box),
  instead of picking the other one up.
- **R-Bay:** in portrait, the chosen auction shows everything: its types, IVs and the last bids.

### Changed
- **Boxes:** the pad's Poké Ball glows red while you carry a Pokémon and flashes green when you
  put it down, instead of a Poké Ball materializing on the pad for each move.

## [0.2.2] - 2026-11-02

### Fixed
- **Slots:** the pay table's Pikachu rows say where Pikachu pays: on the first reel, or the
  first two (it pays only from the left).

## [0.2.1] - 2026-11-02

### Added
- **Slots: more lines.** Play one, three or five lines (Up / Down, or the LINES button): the
  middle row, the top and bottom rows, both diagonals, each line its own bet. Every line pays the
  same share back; the winning ones glow after the banner.

## [0.2.0] - 2026-11-02

### Added
- **GTS.** Wonder Trade (send one, get a surprise back from a Trainer somewhere in the world:
  a globe search, the Poké Balls swapping on the pad, the reveal) and the Global Trade Station
  (Trainers' listings every half hour; deposit one of yours asking for a species and level,
  answered in real time when the ask is fair). Received Pokémon are traded ones (their own OT:
  more EXP, obedience by badges) and trade evolutions play the game's own scene. A deposit is kept
  in the save.
- **Slots.** Team Rocket's slot machine, played with money (₽50 to ₽1,000 a spin): three reels,
  three of a kind on the line pays up to the 500× Rocket jackpot, about 92% paid back over time.
  The rarer wins drop Rocket Tickets for the prize corner: items, TMs, a Master Ball and six
  Pokémon (their level grows with your badges), delivered onto the pad. Tickets are kept in the
  save. The machine puts on a show: a pull-lever, reels that flash as they land, the last reel
  held back when two match, tiered win banners with coin showers and a count-up, tickets flying
  to their counter; prizes by rarity with a progress bar and confetti.
- **R-Bay.** Team Rocket's auction house for Pokémon: twelve three-hour auctions at a time on
  the device's clock, a new one every fifteen minutes. Six tiers from Common to Mythical
  (WoobleDex's Pokémon too), levels that climb with your badges, IVs shown on each listing and
  reflected in the bidding. Rocket bidders compete (keener in the higher tiers); you set your
  maximum and R-Bay bids for you. The maximum is held, a win returns the change and sends the
  Pokémon to the party or the PC with its listed IVs, a loss refunds it all. My Bids, and a count
  on the icon when an auction ends. Bids and results are kept in the save. The Hot Auction card
  spotlights the most wanted listing (SELECT jumps to it); prices flash up on new bids, the last
  ten minutes pulse red, taking the lead throws confetti, and losing it is announced.
- **Mart.** A Poké Mart on the desktop: Poké Balls, medicine, battle items and Repels bought
  straight into the Bag, more of them with each Gym Badge (locked ones say how many badges they
  need). A purchase appears on the pad and goes up into the Bag; Sell takes the Bag's items for
  half their price, and they leave off the pad. Ten Poké Balls at once come with a Premier Ball.
  Prices and names are the game's own.

### Fixed
- **Boxes with WoobleDex's Bigger PC.** All 40 boxes show (L and R go on past box 14), not only
  the first 14; the GTS looks through all of them too.

## [0.1.1] - 2026-11-01

### Changed
- **Items: how many.** Left and Right change it by one, Up and Down by ten (they were the other
  way round).

### Fixed
- **Items from other mods have their pictures.** WoobDex's Exp. Candies, Dynamax Candy, Max
  Mushrooms and the rest showed blank in Items and on the pad: the icon now comes from the Bag's
  own drawing, which those mods add their art to (painted once and kept).

## [0.1.0] - 2026-11-01

### Added
- **Arrange the desktop.** A long press on an app (or SELECT) and the icons wiggle: drag one
  between the home screen and the dock (up to six there), or carry it with A and the D-pad. Held
  at the grid's edge it turns the page. Done, B or a tap on nothing ends it; the arrangement is
  kept in the installation's settings for every PC (an app a PC doesn't show keeps its place).
- **A macOS / iOS look for every window.** A toolbar with the red, yellow and green lights; white
  cards on a soft grey; segmented switches (Bag | PC, Inbox | Held, Fill | Stretch); chevrons;
  hairline separators; capsule buttons with a blue focus ring for the controller; popover menus
  and alerts for the sheets; a System Settings sidebar.

- **The PC as a desktop.** Every Pokémon Center PC and the bedroom PC open a desktop in a monitor:
  a boot screen with the W, a home screen of apps, a dock and a menu bar with your name, money and
  the time. Boxes, Oak's PC and Hall of Fame open the game's own screens and come back to the
  desktop; About; Log Off (B or the power button asks first). Buttons, touch and the mouse all
  work, and the layout fits wide, small and upright windows. The game's "booted up the PC" and
  "Which PC should be accessed?" lines are skipped (the boot does their job); the boot's loading
  bar fills before the desktop fades up.
- **Boxes:** the Pokémon Storage System as our own window.
  - The party, any of the 14 boxes, and a preview of the Pokémon under the cursor (with WoobleDex: its Dynamax Level as a gauge and a G-Max badge for the Gigantamax Factor).
  - Three cursor modes on SELECT or their icons under the box: Select (options: Move, Summary, Item, Release), Swap (pick up and put down; drag and drop with the pointer) and Drag (a rectangle of Pokémon moved together, keeping its shape).
  - The box menu: Jump, Rename (the game's naming screen) and Wallpaper (the game's wallpapers).
  - The Summary and naming screens come back to the window as it was.
  - The game's rules hold on all five games, and a Pokémon crossing between the party and a box shows as a Poké Ball on the pad.
- FireRed / LeafGreen's Help no longer opens on L / R while the desktop is up.
- **Items:** the Bag and the PC's item storage side by side in a window: move items across (how
  many, or SELECT for the whole stack), Bag pockets on L / R, sort the PC by name or pocket, toss.
  Important items stay in the Bag.
- **A shelf under the monitor,** with a digitization pad in its middle:
  - It lights up while Items is open.
  - It shows each item crossing: dropping onto it and digitizing away into the PC, or digitizing in and fading into the Bag.
  - Opening Boxes drops a Poké Ball onto it (with a bounce), and its button slowly glows red while Boxes is open; closing Boxes flashes the button green and lifts the ball off. It sinks into the pad while a Pokémon crosses.
- **Mail:** the mailbox as an inbox: read a letter, move it to the Bag, give it to a Pokémon; a
  Held folder for the party's mail, with Take. FireRed and LeafGreen included.
- **Decorate** on Ruby, Sapphire and Emerald's bedroom PC: the game's Decoration menu.
- **Settings:** Language (English, French, German, Spanish, Italian, Japanese, Brazilian
  Portuguese; one editable `lang/*.lua` each, and any a player adds; kana and CJK drawn with the
  engine's Plain Pixel face) and Wallpaper (the classic colours, five drawn wallpapers tinted
  per game, and the pictures in `wallpapers/`, shown Fill or Stretch). Kept for the installation.
- Options: Desktop (on), Boot Screen (on), 24-Hour Clock (off).
- An app registry other mods can add to (`exports.apps.register`).
