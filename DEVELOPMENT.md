# WoobOS: development notes

For people working on the mod. Players want [README.md](README.md).

## Layout

| File | What it is |
|---|---|
| `main.lua` | Wiring: loads the modules below, the engine reads they need (session, clock, the Pokédollar glyph), options, `mod.exports` |
| `src/ui_kit.lua` | The drawing kit: page layout on the window's safe area, rect / hit pools, memoised colours, cached gradient meshes, text, the W logo, hints, toast, the switch, the stepper's rule, a sound queue |
| `src/apps.lua` | The app registry and the built-in apps |
| `src/kanto_gear.lua` | Slots, R-Bay and the GTS as Kanto Gear apps, through its public hook |
| `src/icons.lua` | The pictures an app's icon can use: other mods choose one by name |
| `src/apps/appstore.lua` | The App Store window: the removable apps, GET / OPEN, an app's page |
| `src/desktop.lua` | The desktop: monitor, boot, menu bar, home grid with pages, dock, W menu, sheets, buttons / touch / mouse |
| `src/shell.lua` | The PC menu takeover, the UI stack layer, the `render.hud` / `input.pointer` / `input.wheel` / `script.command` hooks, the touch pad hide |
| `src/goods.lua` | What the cart's sellers outside a Mart have: each list's goods by its number, for the dialogue's counter |
| `src/apps/counter_view.lua` | The dialogue's counter: a list of goods with pictures, prices, a description, what the player has |
| `src/inventory.lua` | The item model: PC and Bag rows, withdraw / deposit / toss / sort (the PC's list; a Bag pocket's slots, as the game's own Bag moves them, except the pockets the game keeps sorted) through the engine's `Storage` and `Bag` |
| `src/mailbox.lua` | The mail model: inbox and held rows, to Bag / give / take on the engine's mail pool |
| `src/apps/items.lua` | The Items window: Bag \| PC commander |
| `src/apps/mail.lua` | The Mail window: folders, list, the open letter, the party picker |
| `src/apps/settings.lua` | The Settings window: Language, Wallpaper, Watch (the START row, the banners), Map (the 3D Town Map) |
| `src/auction.lua` | R-Bay's market: auctions worked out from the save's seed and the clock, eBay proxy bidding, bids / results in `mod.save` |
| `src/owned.lua` | Which species are in the party or the boxes now (read once a second while a window draws): R-Bay's and the GTS's Poké Ball by a name (`K.haveMark`) |
| `src/origin.lua`, `src/ds/origin.lua`, `src/gb/origin.lua` | Where a Pokémon WoobOS hands out is from, so PKHeX takes it: hatched, met, wild or an event's, with the personality and IVs that go with it. The first is Gen 3's and the numbers the DS games' builds on |
| `src/apps/auction.lua` | The R-Bay window: Browse \| My Bids, the IVs, the max-bid stepper |
| `src/gts.lua` | The GTS: strangers and their Pokémon (traded, their OT), the trade rules, Wonder Trade, the deposit and its match, the listings |
| `src/apps/gts.lua` | The GTS window: Wonder Trade's picker, the globe search and the reveal; the listings; My Deposit |
| `src/slots.lua` | Volt Switch Slots (was Rocket Slots): the reels, the pay table, spins (the win held until the reels stop), Rotom's tricks, tickets and the prizes (R//OCKET.EXE's Prize Vault shows them) |
| `src/pcgames.lua`, `src/apps/pcgames.lua` | The PC Games mod's screen kept in a window: catching its layer, the picture |
| `src/apps/slots.lua` | The Slots window: the stage, the reels' roll, the pay ladder and table, free spins, Auto, Prizes |
| `src/mart.lua` | The shop model: the badge-gated stock, buy / sell on the session's money and the engine's `Bag` |
| `src/apps/mart.lua` | The Mart window: the shopfront (the game's clerk talking in a speech bubble), Buy \| Sell, a tabbed list, the chosen item on its stand with its stepper |
| `src/boxes.lua` | The Pokémon model: party and boxes through the engine's `Storage` (take / fits / place / putBack, release, items, the preview's words, the send-to box) |
| `src/apps/boxes.lua`, `src/apps/boxes_view.lua` | The Boxes window: state, buttons, pointer, modes (`boxes.lua`); its drawing (`boxes_view.lua`) |
| `src/i18n.lua`, `lang/*.lua` | The words, by language (`lang/en.lua` the master) |
| `src/settings.lua` | The Settings app's choices, kept in `mod.cache` (`settings.lua`) for the installation |
| `src/wallpaper.lua` | The drawn wallpapers and the `wallpapers/` folder's pictures, painted once into canvases |
| `src/notify.lua` | The notifications: a list, the banners' queue, the card, the field's banner |
| `src/notes.lua` | The notifications drawer (both devices): the pull, the cards, swiping one away, Clear |
| `src/bank.lua`, `src/apps/bank.lua` | The Bank: the balance and its log in `mod.save` "bank", deposits, withdrawals, the wallet's overflow, daily interest; its window |
| `src/journal.lua` | What the player does, from the engine's events: this week's counts, a log of notable moments, and the News's box scores (the last two trainers beaten, the latest Gym, the latest catch), in `mod.save` "journal" |
| `src/challenges.lua`, `src/apps/challenges.lua` | The week's five goals from the journal's counts, their rewards and the bonus; its window |
| `src/errands.lua`, `src/apps/errands.lua` | Errands: the board, teams held in `mod.save` "errands" while out, the grade, collecting (EXP through the Day Care's); its window |
| `src/swarm.lua` | The daily swarm: a route and a species from the game's own wild tables, and the `encounter.species` hook's turn |
| `src/news.lua`, `src/apps/news.lua` | The News: the broadcast built from the world and the journal; the studio window |
| `src/frost.lua` | Frosted glass: the screen caught in a canvas while the drawer shows, a small copy blurred under it |
| `src/map3d/model.lua` | The 3D map's model: every region from `world.lua` (Hoenn; Kanto and the Sevii Islands' three pictures); with no maps (headless) from the game's Town Map (its picture a heightmap and its colours, its grid the places); the census's Centers / Marts / Gyms, the badges, the player's position, Fly's checks; the background build (`prepare` / `step`) |
| `src/map3d/world.lua` | A region built to scale from the game's own maps (Hoenn, Kanto, the Sevii Islands): placement, each tile's class, the doors and footprints, heights, the coarse terrain |
| `src/dex.lua` | The Pokédex's model: the regional and National lists, seen and caught, each Pokémon's page from the cart (and WoobleDex) |
| `src/apps/pokedex.lua`, `src/apps/pokedex_view.lua` | The Pokédex window: the grid and the page, its tabs; its drawing |
| `src/map3d/cache.lua` | A region built to scale kept on disk (`mod.cache`): its outline, terrain, meshes and pictures, read back while the stamp (versions, the maps' fingerprint) matches |
| `src/map3d/render.lua` | The 3D map's drawing: meshes, the shader, the depth canvas, the camera (`camera` / `project`), day and night; a flat fallback |
| `src/map3d/scene.lua` | The 3D map's window: the camera, pins, the beacon, the card, the controls (the Map app and the Town Map) |
| `src/map3d/towns.lua` | The 3D map's towns: sizes by tier, roofs by name, the signature structures and landmarks, the Center / Mart / Gym, trees |
| `src/phone.lua`, `src/apps/phone.lua` | The Phone: Match Call's contacts (Emerald) or Trainer's Eyes' (Ruby / Sapphire), the game's calls, recents / favourites in `mod.save` "phone"; its window |
| `src/condition.lua`, `src/apps/condition.lua` | Condition: the contest conditions, the search, the Pokéblock case and feeding; its radar window |
| `src/ribbons.lua`, `src/apps/ribbons.lua` | Ribbons: who wears what, the game's words and pictures; its window |
| `src/hall.lua`, `src/apps/hall.lua` | The Hall of Fame: the game's records, newest first; the trophy case |
| `src/oak.lua`, `src/apps/oak.lua` | Oak's PC (FireRed / LeafGreen): the Kanto counts and the game's rating |
| `src/pokenav.lua` | The PokéNav takeover: stand-in screens for every feature, which open our apps |
| `src/townmap.lua` | The third host: the 3D map full screen in place of the game's Town Map / Fly map |
| `src/gb/main.lua` | The Game Boy games' wiring (Red / Blue / Yellow, Gold / Silver / Crystal): main.lua hands over to it on generation 1 or 2 |
| `src/ds/main.lua`, `src/ds/host.lua` | The DS games' wiring (generations 4 and 5) and what their hosts share |
| `src/gen4/host.lua`, `src/gen5/host.lua` | HeartGold / SoulSilver's host, Black / White's |
| `src/ds/apps.lua`, `src/gen4/*.lua` | the DS games' apps' models, the shared windows' interfaces over the DS save and cart |
| `src/api3.lua` | The engine's mod API 3: which hooks go on its converted buses, which on the plain one, and why |
| `src/pick.lua` | `exports.boxes`: another mod asking the player for a Pokémon, on every game |
| `src/gb/host.lua` | Their host for the shell: the game's state stack, sounds, the free test, the PC takeover, the START rows, Gen 2's Pokégear and decorations |
| `src/gb/data.lua`, `src/gb/art.lua` | Their facts (species, names, types, items, money, Badges) and pictures (icons and front pictures baked in colour once) |
| `src/gb/boxes.lua`, `items.lua`, `mail.lua`, `hall.lua`, `mart.lua`, `dex.lua` | Their models, each with its Gen 3 counterpart's interface |
| `src/gb/port.lua`, `src/gb/play.lua` | What the shared models (Bank, R-Bay, Slots, GTS, Errands, Challenges, the journal, the swarm, the News) ask of a game there; the swarm's routes and the events as the journal reads them |
| `src/gb/map3d.lua` | The 3D map's model there: the outdoor maps built to scale |
| `src/arrange.lua` | Arranging the home grid and the dock: the long press, carrying an app, `dockApps` / `homeApps` |
| `src/gear_panel.lua` | The Kanto Gear's own host: Slots, R-Bay and the GTS on its screen, a battle's menus there (`gearMenus`) |
| `src/gear_setup.lua` | Both of them wired for the Game Boy and the DS games (main.lua wires the GBA ones itself) |
| `src/hint_keys.lua` | The hints' buttons as the player's own: keycaps for the bound keys, the controller's shapes, the plain caps on touch |
| `src/sfx.lua` | The menus' own sounds, by part (`ui.move`, `ui.back` ...), or the game's in their place |
| `src/fieldcall.lua` | A phone call in the field (Emerald): the banner that rings, the earpiece box, in place of the game's call window |
| `src/haptics.lua` | Haptics: a controller's motors or a phone's, for the moments that matter |
| `src/typefaces.lua`, `src/ui_atlas.lua` | The typefaces offered by the language's letters; the atlas's pictures (types, badges, pockets, the ball, ♀ / ♂) |
| `src/light_colors.lua` | The PC's light strips' palettes |
| `src/apps/type_art.lua` | Each type's and pocket's picture, painted once into a canvas |
| `src/menus.lua`, `src/apps/menus.lua`, `src/apps/summary_ctl.lua`, `src/apps/boxes_summary.lua` | The modern menus' takeover (Summary, Party, Bag) and their host window; the summary's controller and drawing, shared with Boxes |
| `src/party.lua`, `src/apps/party.lua`, `src/apps/party_view.lua` | The Pokémon menu: its rules, its state and input, its drawing |
| `src/bag_rules.lua`, `src/apps/bag.lua`, `src/apps/bag_view.lua` | The Bag: its rules (use, give, toss, sell, the catch chance), its pages, its drawing |
| `src/titlemenu.lua`, `src/title_gen3.lua`, `src/gb/title.lua`, `src/apps/titlemenu_view.lua`, `src/title_shaders.lua`, `src/titlelogo.lua` | The title menu: its state, the game's side of it per family, its drawing, each game's scene, the game's own logo |
| `src/newgame.lua`, `src/newgame_gen3.lua`, `src/gb/newgame.lua`, `src/apps/newgame_view.lua` | The New Game screens: the same, over the professor's speech |
| `src/savepad.lua`, `src/apps/savepad_view.lua` | The touch save screen: the game's SAVE as a page of that sheet |
| `src/startpad.lua`, `src/apps/startpad_view.lua` | The touch START menu: the game's rows as keys, their order, its presses; its drawing over an instance of the battle panel's buttons |
| `src/battle_sounds.lua` | A battle's menus with our own sounds, while they're drawn by us |
| `src/battlepad.lua`, `src/gen4/battlepad.lua`, `src/battle_gimmicks.lua`, `src/apps/battlepad_view.lua`, `src/battle_words.lua`, `src/class_mark.lua`, `src/battle_shaders.lua` | The touch battle panel: when it's up and its presses in the game's menu, its drawing, its lettering, a move's class as a mark, its shaders |
| `src/lastball.lua`, `src/lastball_gen3.lua`, `src/gb/lastball.lua`, `src/gen4/lastball.lua`, `src/gen5/lastball.lua`, `src/apps/lastball_view.lua` | The last Ball again: its rules, each engine's throw, its button by the game's own menu |
| `src/scenes.lua`, `src/evolve.lua`, `src/caught.lua`, `src/keyboard.lua`, `src/apps/evolution.lua`, `src/apps/caught.lua`, `src/apps/scene_fx.lua` | The staged scenes: an evolution, a first catch's page, the nickname keyboard; their windows and shared effects |
| `src/trainercard.lua`, `src/apps/trainercard.lua` | The trainer card's takeover and its window (tiers, pages, the turn; the trainer's picture trimmed to its drawn pixels once, `Tc._trimmed`, through a canvas at `dpiscale = 1`: Android is always high-density, and a canvas whose pixels are read back, or that keeps pixel art, must say so (desktop_test lists the few that don't), its scale floored only when that loses under 15%, `Tc.fill`) |
| `src/options_row.lua`, `src/options_screen.lua`, `src/mods_screen.lua`, `src/controls_screen.lua`, `src/apps/options.lua` | OPTIONS > WOOBOS, the OPTIONS / MODS / CONTROLS screens over the engine's own, drawn by one window |
| `src/notice.lua`, `src/apps/notice.lua`, `src/apps/look_previews.lua` | An update's notice, asking once about what it brings; its previews |
| `src/boot_look.lua` | The PC's boot and the notice's install page: the W, its glow, the bar |
| `src/pokecenter.lua`, `src/apps/pokecenter.lua`, `src/apps/pokecenter_view.lua`, `src/lighting.lua`, `src/nurse_art.lua` | The Pokémon Center: catching the nurse's script, the counter's window and drawing, its light pass, the nurse's sprite |
| `src/realshop.lua`, `src/shop.lua`, `src/shop_themes.lua`, `src/apps/stall_view.lua` | The real shops: the counter's takeover, its model, each shop's look, the stalls out in the open |
| `src/decorate.lua`, `src/apps/decorate.lua` | Decorate (Ruby / Sapphire / Emerald's bedroom and secret base): the game's decorations, placing with its cursor |
| `src/apps/radio.lua` | The Radio window (Gold / Silver / Crystal's Pokégear) |
| `src/story.lua`, `src/spawn_area.lua`, `src/size_art.lua` | The story's beats for the News; WoobleSpawns' places for the Pokédex's Where tab; the Size tab's trainer |
| `src/marks.lua`, `src/map3d/objectives.lua`, `src/map3d/objectives_view.lua`, `src/map3d/shop_kind.lua` | The map's markers; Map Objectives (read from the cart), their card, what a shop sells |
| `src/gps/graph.lua`, `src/gps/read2.lua`, `src/gps/read3.lua`, `src/gps/read4.lua`, `src/gps/read5.lua`, `src/gen4/gps.lua`, `src/gen5/gps.lua`, `src/gps/route.lua`, `src/gps/arrow.lua` | The GPS: the walk graph over each generation's maps, the route, the field's arrow |
| `src/casino.lua`, `src/casino/*.lua`, `src/cage.lua` | R//OCKET.EXE's R-Chips and Pokédollars, the Ledger, dice, cards and records; each table's model (roulette, blackjack, Hold'em, the race, the fights and their fighters); the Cage's exchange and pawns |
| `src/apps/casino.lua`, `src/apps/casino_lobby.lua`, `src/apps/casino_prizes.lua`, `src/apps/casino_cage.lua`, `src/apps/casino_kit.lua`, `src/apps/casino_<table>.lua` | The R//OCKET.EXE window: the lobby, the Prize Vault, the Cage, the shared pieces, each table's window |
| `src/pmd_art.lua`, `src/pmd_data.lua` | PMD SpriteCollab's sprites for the Casino (`assets/pmd/`) and their frames |
| `src/gb/menus.lua`, `party.lua`, `bag.lua`, `scenes.lua`, `options.lua`, `trainercard.lua`, `pokecenter.lua`, `realshop.lua`, `radio.lua`, `objectives.lua` | The Game Boy games' versions of the modern menus, the scenes, OPTIONS, the trainer card, the Pokémon Center, the shops, the Radio and Map Objectives |
| `src/gb/gen3_icons.lua`, `src/gb/parcel.lua` | Gen 3's item pictures on the Game Boy games; Oak's parcel with Poké Balls in the Bag (Red / Blue / Yellow) |

## How the PC is taken over

The game's PC scripts open their menu through `src.ui.game3.pc_menu`'s `show(opts)`, looked up when
they run (`scripting/adapters.lua` `openPc`). The shell wraps that one function, once per process
(`PcMenu.__woobOs`, which calls the current mod instance), and opens the desktop for
`startMode == "select"` (a Pokémon Center PC's menu) and `opts.bedroom` (the bedroom PC). Every other
call (the storage menu, the player's PC menu the scripts open after a choice) is the game's own.

A `script.command` hook skips the two lines the scripts show in front of those menus ("X booted up
the PC." and "Which PC should be accessed?"): the msgbox before the menu and the prompt the menu
script prints, found by the rows that follow them (`Sh.skips`). With the Desktop option off they
stay.

An app ends the desktop with the row the game's own list (`PcMenu._rootEntries`) has for it, so the
script carries on as if that row was chosen and comes back to the PC menu, which is the desktop
again (without the boot, the app's icon zooming back). Logging off hands back 127. Decorate (the
Ruby / Sapphire / Emerald bedroom) is a window (`src/decorate.lua`, `src/apps/decorate.lua`). Toss and
Put Away happen in it. Placing goes through `ctx.over`: `Dc.place` opens the game's Decoration menu,
sets its list state on the chosen decoration and feeds it an A, then watches `handleInput` until the
cursor mode ends and closes the menu on the black, before its list can show. Only dolls and cushions
go in the bedroom, as in the game, so Put Away only has sprites to deal with.

Items and Mail never go through the script: they are windows inside the desktop and change the
session the way the game's own screens do (`Storage.withdrawItem` / `depositItem` / `tossItem`,
`Bag.add`, the mail pool's `giveMailToMon2` / `takeMailFromMon` / `clear`). Nothing marks the save;
the player's next save writes it. The rules: important items (`importance ~= 0`) stay in the Bag
and can't be tossed (Emerald's rule, for every game); Move to Bag erases the message (as the game
does); a Pokémon holding an item can't take mail.

## Adding an app (from another mod)

Register your app when the game is ready, so it doesn't matter which mod loads first. WoobOS is
optional for you: `mod.find` gives nil when it isn't installed.

```lua
return function(mod)
  mod.events:on("game.ready", function()
    local wos = mod.find("woob_os")
    if not wos then return end
    wos.exports.apps.register({
      id = "my_app",                  -- unique; keep it the same, the player's arrangement is kept by id
      label = "My App",               -- under the icon, about 10 letters
      glyph = "flame",                -- one of the icons below
      color = { 232, 96, 40 },        -- the tile, red / green / blue, each 0..255
      order = 60,
      available = function(ctx) return true end,
      window = function(ctx, env)     -- or open = function(ctx) ... end
        local K, title = env.K, "Hello from my mod"
        return {
          title = "My App",
          draw = function(body) K.text(title, body[1] + 8, body[2] + 8, 7, K.UI.label) end,
          hints = function() return { { "B", "Close" } } end,
        }
      end,
    })
  end)
end
```

`register` returns `true`, or `false` and why: a repeated id, no `open` or `window`, an icon that
isn't in the set, or a colour that isn't `{ r, g, b }` from 0 to 255 (love's 0..1 colours are refused,
they'd come out black). The reason also goes to the log. `game.ready` can fire again in a session: a
second `register` with the same id is refused and does no harm. The icon is white, so pick a tile
colour it shows up on.

**The icons** (`wos.exports.apps.icons()` lists them):

![The icons](docs/app-icons.png)

`controller` `screen` `headphones` `speaker` `cube` `letters` `check` `eye` `glove` `hook` `reel`
`flame` `flower` `weight` `medal` `chart` `pokeball` `fish` `mic` `building` `bag` `shoes` `cloud` `at`
`bell` `speech` `internet` `send` `network` `wifi` `database` `pencil` `pokedollar`

The built-in apps' own pictures work too (`ball`, `mail`, `cart`, `rocket`, `slots`, `globe`, `map`,
`phone`, `radar`, `ribbon`, `gamepad`, `home`, `trophy`, `dex`, `power`, `logo`, `gear`), though
`ribbon` and `gamepad` have their own apps' colours painted in. Or draw your own:
`glyph = function(K, cx, cy, size, alpha) ... end`.

Other fields: `dock = true` starts it in the dock, `pad = false` keeps it off WoobPad, and
`badge = function(ctx) return n end` puts a count on its corner (read once a second).

**The App Store.** Every app another mod registers is listed there, under From Your Mods, and the
player can remove it or get it back. `tagline` (the row's few words), `description` (its page) and
`by` (your name or your mod's) fill in its listing. A removed app stays registered and is just left
out of `apps.list`, so `available`, `badge` and a notification's tap are unaffected by it; don't
count on the icon being there. In the registry, `removable = true` is what puts an app in the store:
`exports.apps.register` sets it, and of the built-ins only the Mart, GTS, R-Bay, Slots and PC Games
have it. The removed ids are Settings' `removedApps`, for the installation, like the arrangement. A
window can call `ctx.refreshApps()` after changing them and `ctx.launchApp(id)` to open another app.

`ctx`: `session`, `mode` (`"select"`: a Pokémon Center's PC, `"bedroom"`: the player's own PC, `"pad"`:
WoobPad, anywhere), `family` (`"frlg"` / `"rse"`), `row(id)`, `finish(row)`, `done()`, `logoff()`,
`over(open)`, `original(opts)`, `sheet(kind)`. A `window` is the simplest fit: it works on the PC and on
WoobPad alike, where `finish` and `row` have no PC script to go back to.

A window instead of `open`: `window = function(ctx, env) return win end`, where `win` has `title`,
`draw(body, clock, portrait)` (body in units; hits as `K.addHit(rect, "win", arg)`),
`input(input, nav)` (true when handled; a B it leaves closes the window), `tap(arg, x, y)`,
`scroll(dy, x, y)`, `hints()` and `close()`; `swipe(phase, dx, x, y)` for a finger sideways (`"begin"` ->
true to take it, then `"moved"`, `"released"` / `"cancelled"`: the hosts' half is the kit's `K.swipeMove` /
`K.swipeEnd`, the window's `K.swipeTo` / `K.swipeX`; the summary, the Pokédex's page and the Bag's pockets turn by it). A list the wheel or a drag scrolls keeps its top as a
fraction of a row (it stays where it was left): draw from `floor(top) + 1`, each row at
`(i - 1 - top) * ROW_H`, under a scissor of the list with its hits clipped to it (`K.addHit(rb,
"win", i, area)`); a loop from `top + 1` misses every row once the top is a fraction (the Phone,
Condition and Ribbons emptied that way; the PokéNav test scrolls each between rows). `env` has `K`, `session()`, `se(name)`, `now()`,
`itemIcon(id, x, y, size, alpha)`, `monIcon(species, x, y, size)`, `monIconOf(mon, x, y, size, frame,
alpha)`, `boxWall(id, x, y, w, h)`, `itemName(id)`, `monPic(species, x, y, size)` (its front picture -> true when drawn),
`amount(n, x, y, size, c, measure)` (money with the game's sign -> its width) and
`pad.transfer(id, dir, kind)` (kind `"ball"`: a Poké Ball instead of an item). The garbage rules below apply.

**The look.** Windows share the kit's macOS / iOS pieces, so a window from another mod can match:
`K.UI` (the system colours), `K.card`, `K.selection` (accent while the list has the focus, grey
when not), `K.hairline` / `K.vline`, `K.chevron`, `K.button` (`"accent"`, `"danger"`, `"gray"`,
`"tinted"`; `focused` draws the focus ring), `K.segmented`, `K.dim` + `K.sheet` for sheets and
popovers, `K.scrollbar` and `K.bold`. The desktop draws the toolbar (the red, yellow and green
lights, the title) and fills the body with `K.UI.grouped`; a window draws its cards on that.

A window may also have:
- `pointer(phase, x, y)` (units). It then gets every press, move, release and cancel inside it,
  plus `"hover"`; returning true from `"released"` means it used the release. A release it doesn't
  use, with no drag, is a tap as usual.
- `pad = true`, which lights the shelf's pad.

`ctx.over(open, state)` opens one of the game's screens. When it closes, the window comes back at
once, handed `ctx.resume = { app, state }`. Boxes uses this for Rename (its Summary is its own).

## Kanto Gear

`src/kanto_gear.lua` registers Slots, R-Bay and the GTS with Kanto Gear's public hook
(`exports.modules`, api 1) at `game.ready`, once, and only when that mod is on. No Kanto Gear file is
involved and none of its code is used. The Silph Store and the App Store are independent.

A tile opens the app on its own screen, separate from the PC's and WoobPad's windows: `src/gear_panel.lua`, a
second `src/townmap.lua` host (`keepHits`, because it shares the kit with whichever other host drew that
frame) with nothing on the game's stack, so the game runs on. Physical buttons stay with the game; the app
takes touch and the mouse. While `shown` is true the Gear stands down and hands over the layout, so:

- With a separate display (`SecondScreen.available()`, and the Gear not in a combined layout just before it
  opened), a 744 x 648 canvas (the shape of the Ayn Thor's lower screen; the engine can't ask a display its size) goes out at 30 frames a second and taps come back through `pollTouch`. The
  desktop companion sends only presses and releases, so a release elsewhere is treated as a drag.
- Otherwise it sits in the window through `render.viewport` / `render.window`, where the Gear's combined layout
  was, or under the game in the bottom half.

A save loaded closes it on `save.loading`, before the engine swaps the session in (a table's held win settles into
the session on close: on `save.loaded` that would be the save just loaded). It opens only when `Sh.free(game)`, and locks (`opts.locked`: the toolbar's way back still works) whenever
the game above stops being free, because these apps change the party and the money. A GTS evolution runs on
the game's screen through `ctx.over`, locked, and the window is made again after.

## Arranging the desktop

`src/arrange.lua` (Ar) is the model: `Ar.place(apps, dockText, gridText)` lays the available apps
out by the kept arrangement (named apps in order, the rest by `app.dock`, the dock capped at
`Ar.DOCK_MAX` = 6), `Ar.encode` writes it back (ids this PC doesn't show stay in their list), and
`Ar.move` moves one app between the two lists. The texts are comma-separated ids in Settings
(`dockApps`, `homeApps`), read and written through main.lua's `layout` / `saveLayout`.

In desktop.lua, `r.edit` is the wiggle mode and `r.carry = { app, list, i, ptr, x, y }` the app in
hand. The app stays in its list as it's carried: `carryTo(list, j)` moves it live, so the others
make room. The pointer's target is worked out against the dock as wide as it will be with the app
in it (`carryToPointer`), so it doesn't hop as the dock re-centres. A long press (`D.LONG_PRESS`,
not moved past 4 px) is checked in `D.draw`; while arranging, a press on an icon picks it up at
once. Each drop saves.

## Boxes

`src/boxes.lua` wraps the engine's `Storage`:
- **How many boxes:** `Bx.BOXES` is read live (a metatable field) from the engine's
  `Storage.TOTAL_BOXES_COUNT`, which WoobleDex's Bigger PC raises to 40; a box's addresses are made
  the first time they're asked for.
- **Moves:** `pickUpMon`-style taking, done by hand so a group is taken all or nothing; then
  `placeHeldMon` (healing in a box, compacting the party, the quest log) and `restoreHeldMon`.
- **Rules,** applied on every game: the party keeps a Pokémon that can battle; mail holders stay
  out of boxes; no releasing Eggs, mail holders or the last usable Pokémon; on Ruby/Sapphire, the
  game's Surf/Dive release rule.
- **Groups:** a box group keeps its shape (`dx` / `dy` from its top-left cell); a party group goes
  on the end.
- **On close:** the window puts back anything held, and sets the game's send-to box (the variable
  and flag the game's own screen sets).
- **Dynamax (WoobleDex):** `Bx.dynamax()` returns WoobleDex's `exports.dynamax` (main.lua looks it
  up with `mod.find("national_dex_gen3")`) or nil. `Bx.info` reads `canDynamax`, `level` and
  `canGigantamax` once per Pokémon: `info.dmax` (0-10; nil without WoobleDex or for a Pokémon that
  can't Dynamax) and `info.gmax`. The preview draws a ten-segment gauge row and a G-Max badge over
  the picture's foot. Nothing is written to the Pokémon.
- **The caches hold no Pokémon:** `Bx.info` and `Bx.summary` are kept per Pokémon in weak-keyed tables, and LuaJIT
  has no ephemerons -- a value that points back at its key keeps the entry for good (every throwaway Pokémon
  shown, picture and all). So neither keeps the mon; the summary's page answers `page.mon` through a weak side
  table (`monOf`, the `WEAKMON` metatable). menus_test frees one to check.
- **Help:** FireRed/LeafGreen's Help opens on L/R and stops the game's update. The shell sets
  `help_system.enabled = false` while the desktop is up, the same way as the touch pad.
- **The touch pad** (the engine's TouchControls: shown only on Android / iOS while no controller's in use; its
  buttons take their touches before `input.pointer`): put away for our screens, which are made for touch, and
  left out (`pad(true, keepTouch)`, the help still off) only where a button is needed: `Sh.needsButtons` (the
  full-screen 3D map, `ctx.app == "map"`, whose only way out is B; PC Games, `winApp.id == "pcgames"`, another
  mod's game on real buttons) and a game screen over a modern menu (`gameAbove` in `Sh.frame`: the evolution,
  the mail reader, Check Tag, an item's own screen, Teachy TV's lesson over our Bag -- they wait on A / B;
  `Sh.pointer` leaves their taps alone). While it's out over a screen of ours, the page is laid out in
  `Sh.touchArea` (the kit's `vp.area`): in portrait down to 8 px above the highest of its buttons, as the game's
  picture sits above them; in landscape the whole screen (the buttons along the sides, as over a battle);
  under a skin, its cutout (`Playfield.cutout`). The PC's / WoobPad's Map app is touch-first (its close button,
  the 3D button, pinch, drag): put away there.
- **Touch ways to button-only actions:** `K.newHold` / `K.holdZone` / `K.holdPointer` / `K.holdStep` (a held
  - / + repeats, by tens after eight; the window's pointer also forwards drags to its scroll, since a window
  with a pointer gets its drags there); the Mart's / R-Bay's number tapped = SELECT (`STEP_ALL` / `STEP_MAX`);
  the Bag's MOVE row and Skip (`A.CANCEL` during `B.pd`; taps otherwise ignored in a lesson, the Old Man's has
  no Skip); the party's Skip; the GTS sheet's Cancel / dim (`NO`), its card (`CARD`) and the picker's
  `PICK_BACK`; the News's `CARD_BACK`; the full-screen toolbar's right action (`win.toolbar() -> label, arg`;
  the Pokédex's Classic).
- **The look:** `src/apps/boxes_view.lua` draws in the Pokédex's glass (`K.backdrop` lit by the
  previewed Pokémon's types, `K.glass` panes). Its motion lives in the view's `mv` (`V.motion`): the
  cursor's highlight glides (`mv.gx/gy`, `mv.px/py`), cells rise in on open and when the box turns
  (`mv.boxAt`, `mv.boxDir`: from the side it turned to), the modes' thumb slides (`mv.mode`), the
  preview pops (`mv.monAt`), a sheet pops in (`mv.sheetAt`). The wallpaper's square corners sit under
  the bezel's thick rounded ring (no stencil).
- **Summary:** our own, in the window: `st.sum = { list, i, rec, tab, move, swap, party, top, ... }`
  while it's up (input, taps, the wheel and drags go to it; `W.pointer` leaves the box alone).
  `Bx.summary(s, mon, T)` makes the page once per Pokémon (cleared by `Bx.forget`): `info` rows (label,
  value, tint), `rows` (each stat's value, IV, EV, the nature's +1 / -1), `radar` + `radarKeys` (the EVs
  clockwise from HP), `moves` (PP, power, accuracy, `desc` from `SummaryData.moveDescription`, `contest`
  from the engine's `rse.contest` `data()`), `memo` (met / hatched / traded, the map section's name
  through `map_sections_extract`), `dmax` / `gmax` only while `Bx.galar()` (main.lua: Galar Rising,
  `max_raids`, found). `Bx.swapMoves` uses the engine's `Pokemon.swapMoves` (PP with the move);
  party only, as the game. The Game Boy model (`src/gb/boxes.lua`) makes the same page from DVs (`ivMax`
  15, HP's from the others) and Stat Exp (`evMax` 65535, five radar corners, no total). The drawing is
  `src/apps/boxes_summary.lua` (the window's fourth argument); its picture is `env.dexSprite` with
  `shiny` (main.lua keeps a shiny's frames apart) and, on the Game Boy games, the Pokémon itself.

### Choosing a Pokémon for another mod

Another mod that asks the player for a Pokémon can use the Boxes window instead of the game's Storage
System (Galar Rising's den does: its `src/pc_pick.lua` tries this first, and falls back to the game's PC
when it says no):

```lua
local wos = mod:find("woob_os")
local boxes = wos and wos.exports and wos.exports.boxes
local opened = boxes and boxes.pick(session, {
  title = nil,                          -- the toolbar's title; nil: "Choose a Pokémon" in the player's language
  prompt = "Who goes in slot 3?",       -- the words in the pill under the box; nil: the same
  party = false,                        -- the boxes alone, as the game's Withdraw; nil: the party column too
  can = function(mon) return true end,  -- false (and the words why, shown as a toast) turns one down: dimmed
  onSelect = function(mon) end,         -- the Pokémon itself (party or box), nothing moved
  onClose = function(picked) end,       -- after onSelect, or B / Back with picked false
})
-- opened false: the Desktop option is off, or something of ours is already up -> your own screen
```

It's `Sh.openFull("storage", ..., { pick = spec })` (`src/pick.lua`, on every game; the Pokémon handed to `can` and
`onSelect` is the game's own record; `isOpen()` while up): `ctx.pick` puts the window in its choosing mode (src/apps/boxes.lua `P`): A on a Pokémon is a sheet
of Choose / Summary, START or the box's name is Jump to Box, SELECT and the modes' icons do nothing, no
carrying, items or release, and the summary never reorders moves. `party == false` -> `st.noParty`: the
view leaves the party out (`geo.partyW` / `slotW` 0, so `cellAt` never finds it; the box gets its room),
the cursor and taps never reach it. `st.canPick(mon)` asks `can` once per
Pokémon (weak-keyed) for the view's dimming and Choose's refusal. The view draws the prompt in an accent
pill where the modes' switch was. Tests: `tests/menus_test.lua`'s last block. Driver: scratchpad
`mrpick_driver.lua` (Galar Rising and WoobleSpritePack switched on for the one run by `mods_run.sh`).

## The shelf

Under the monitor is a shelf (`D.SHELF.h` units; the page is the monitor's 160 plus the shelf, so
the screen keeps its size in units). In its middle is the pad, used for the Poké Ball and for items.

- **The ball.** A window with `ball = true` (Boxes) holds it, when there's a party (read once a
  second). `r.ballPhase` runs off -> `drop` (falls `D.BALL.height` units with a bounce,
  `SE_BALL_BOUNCE_1`) -> `on` (unlit; red, pulsing, while `win.moving()` is true -- Boxes carries
  a Pokémon --, then a green flash over `D.BALL.moved`) -> `done` when the window closes (a green flash, `SE_BALL_CLICK`) -> `lift` -> off.
  Reopening during the flash goes straight back to `on`. Coming back from one of the game's screens
  (`ctx.resume`) sets `r.ballSkip`: the ball is already there. `D.ballState()` gives the phase and
  the glow ("moving" | "moved" | nil). While it sits there a `"ball"` `padTransfer` is dropped (no
  crossing: the glow tells it); elsewhere (GTS, R-Bay, Slots) a Pokémon crosses as a Poké Ball and
  the resting ball, if any, sinks into the pad meanwhile (`D.PAD.ball`).
- **Sizes.** The ball and the item on the pad are both `D.SHELF.item` units across.

The pad lights up while the open window has `pad = true` (Items and the Mart do), and
`env.pad.transfer(itemId, "out" | "in")` plays an item crossing it. "out" (Bag to PC) drops the
item onto the pad and digitizes it away (`SE_WARP_OUT`); "in" (PC to Bag) digitizes it in
(`SE_WARP_IN`), holds it, and fades it into the Bag. One effect plays at a time, at most two
wait, and a waiting one going the same way is replaced, so the pad shows the last item chosen.
Timings in `D.PAD`; `D.padState()` for tests. The Mart uses the same two: a purchase is "in", a
sale "out".

## The Mart

`src/mart.lua` holds the stock: four tabs (Balls, Medicine, Battle, Field) of `{ item id, badges
needed }`, laid out like the later games' badge-tiered Marts. Prices and names come from the
engine's `ItemsData.info` when the tabs are first built (an item without a price is dropped), so
they're each game's own. Badges: `Flags.countBadges` on the live script store
(`scripting.space`'s `getStore()`), read once when the window opens (`st.badges`).

- **Buy:** badges, then money (`session.money`), then `Bag.canAdd`; `Bag.add` before the money is
  taken. Ten or more Poké Balls add a Premier Ball when it fits (the Gen 3 shop's bonus).
- **Sell:** half the price, floored; nothing priced 0 or important. `Bag.remove`, then
  `Prize.apply` (capped at 999,999). The last one sold stops being the registered item.
- **Money in a window:** `env.amount(n, x, y, size, c, measure)` (`D.amount`: the game's
  Pokédollar glyph and the digits, as the menu bar draws them).

Headless the cart's font isn't there and the engine's glyph draw tries loading it again on every
call (about 0.26 KB each), so the test stands in for it while measuring the Mart's garbage; the
probe measures the real one (0.02-0.05 KB a frame, FireRed and Emerald).

The window is a shopfront (`src/apps/mart.lua`):

- **Layout:** a band across the top (`BAND` 34 units, the awning `AW` 7 drawn after the clerk, so
  he stands under it): the counter with the clerk and the till at the left, the speech bubble, and
  Buy | Sell over the money at the right from 200 units wide (under the band when narrower). The list
  (tab chips, hit args `TAB_AT + i`) and the item's card below; portrait stacks them.
- **The clerk:** the game's own overworld sprite. `env.clerk()` (main.lua) looks up
  `OBJ_EVENT_GFX_CLERK` (FireRed / LeafGreen) or `OBJ_EVENT_GFX_MART_EMPLOYEE` (Ruby / Sapphire /
  Emerald) with `Constants.of(game):id("event_objects", ...)`, then `OwSprites.getDraw(id)`. That's a
  16 x 32 sheet of nine frames (0 down, 1 up, 2 left; right is 2 flipped), its size in `width` /
  `height`. The id is kept per game and the sprite asked of `getDraw` on every call, as the field
  does (a lookup once loaded; a miss waits a second), so another mod's sprite set (Facets wraps
  `OwSprites.get`) is his too, chosen before or after. The Game Boy games (src/gb/main.lua) make him
  through `SpriteRenderer.new(def, "woob_os_clerk")`, the call the field makes its people with (Facets
  wraps it): a renderer whose `def` isn't the game's is a mod's sheet, its `image` / `frames` /
  `frameWidth` / `frameHeight` taken as they are (a grey one, neither `trueColor` nor `gbaArt`, painted
  like the game's); else the game's grey sheet painted (`Art.colourSheet`). Kept, and made again on
  `mod.options_changed`. gb_test stands in for such a mod. Drawn at whole pixels
  from the chest up behind the counter. `st.mood` / `st.moodT`: "hop" (a purchase or sale), "shake"
  (left and right: a no), "turn" (Buy / Sell); a glance along the shelves every nine seconds; a
  one-pixel nod while the words type.
- **The words:** `say(key, mood, bad, arg)`, called from actions only, sets `st.say`. The bubble
  builds the lines when the words or its width change (`linesOf`, the News's typewriter: each line's
  typed-out beginnings made then, so the draw makes no strings; a word wider than the line breaks
  between letters, for Japanese), once more a size smaller if they'd overflow. Keys `mart.say.*`:
  - the greeting (`greet`): what a Badge added, else ₽500,000 or more, else under ₽200, else the hour;
  - a purchase: the Premier Ball, ten or more, the tab's line every other time, else thanks naming
    the item;
  - a sale: ₽1,000 or more each is a find, ₽10,000 or more in all a haul, else thanks;
  - a no (`refuse(why)`, the model's reason codes): short of money names the Bank when it's
    installed and holds the rest;
  - Buy / Sell; a tip after 16 quiet seconds (`idle()`, from `W.input`, which runs every frame);
    the clerk tapped.
- **What a Badge added:** `mod.save` "mart" `{ seen }` (`Mt.seen()` / `Mt.see(n)`), written when the
  window opens. Items needing more than `seen` and no more than the Badges now wear NEW
  (`st.newFrom`) for that visit.
- **Coins and the item:** `st.coins` / `st.fly`, set in `act()`, drawn from their start time between
  points the draw keeps (`st.moneyX`, `st.tillX`, `st.standX`, `st.counterX`). The till's drawer
  slides out as the coins land; its display shows the last total (`st.lastTotal`).

## R-Bay

A legendary lot's IVs go with its personality, so they come from a seed (`Origin.draw`, the lot's `roll`), which a bid
keeps for the delivery. A bid whose listing doesn't go with its kind's origin (`Au.asListed`: no seed, under the level, a
shiny one of a kind that never is) is delivered the way it was listed, without one. To check the origins after a change,
export saves with them and run those through PKHeX.Core's `LegalityAnalysis`, every kind at several levels and with more
than one seed: some refusals turn up once in a few thousand (`Or.byChance`). `tests/savefile_test.lua` (Gen 3) and
`tests/origin_test.lua` (the other games) cover the rules it goes by.

`src/auction.lua` stores nothing about an auction. Slot `k` (0-11) runs auction number
`n = floor((t - EPOCH - k * 900) / 10800)`: three hours each, staggered fifteen minutes apart.
`generate(s, k, n)` makes it from a Park-Miller generator seeded by the save (`meta.playthroughId`)
and `k`, `n`: the tier (weights 34/26/20/11/6/3), the Pokémon from that tier's pool, the level
(tier range + 3 per badge, at least its evolution level), the IVs (the best of 1-3 rolls by tier),
the hidden value `V` (the tier's band x `0.6 + 0.8 q^2` x `1 + 0.08` per 31), and the bidders
(a count and keenness by tier, maximums at most `1.35 V`, some sniping in the last ten minutes).

- **Pools,** built once: the cart's #1-386 by evolution stage (`Pokemon.evolutions` inverted;
  first stages Common, middle and lone Uncommon, finals Rare), our own Legendary / Mythical /
  Prized lists, and WoobleDex's `listSpecies` (its `legendary` / `mythical` flags) with
  `evolutionsOf` for the stages. Shedinja never sells.
- **Pricing:** `sim(L, t, mine)` replays the bids up to `t` in time order, the player's
  `steps` (time, max pairs) among them: eBay's proxy rule (one `step(price)` over the
  second-highest maximum, capped at the highest; a tie goes to the earlier bid). A challenger
  under the leader's maximum logs two bids: theirs, then the leader's answer at the new price
  (the top bid shown). No tables made; the last five bids kept in two ring arrays.
- **The player's part** is `mod.save` "auction" (`session.modData.woob_os`): `bids[key]` (the
  listing's species / level / IVs copied, `max`, `held`, `steps`), `results` (newest first, 20 kept),
  `unread`. It rewinds with the save, as the money and the party do. `Au.bid` takes the
  difference from what's `held` (`Au.heldOf`: older saves, all of `max`); outbid (in `Au.bid`,
  or a listings refresh: the window's, or `Au.settle`'s while a bid holds money) it's paid back
  at once and `held` = 0 (a beaten maximum never leads again); `Au.settle` (on `save.loaded`, and the desktop's once-a-second
  `deps.tick`) gives a win through `Party.giveMonToPlayer`, then writes the listed IVs into
  `mon.ivs`, `Pokemon.applyStats` and full HP, and pays the change back with `Prize.apply`. A
  loss refunds what's still held. With no room anywhere, a win waits (`b.won = true`).
- **The icon's count:** an app's `badge(ctx)` (read once a second) sets `app.badgeN`, which
  `appIcon` draws.
- **The window's show** (`src/apps/auction.lua`): `pickHot` (once a second: tier rank, then
  value, bids, ending within 30 min) names `st.hotKey` for the Hot Auction card; `watch(L)` keeps
  `L.seenPrice` / `L.flashT` (a price that moved flashes up) and `L.wasLead` (losing the lead
  toasts); taking the lead throws confetti from a fixed pool (`PARTICLES`).
- **Tests** swap `Au.store` (a fake `mod.save`) and `Au.now` (the clock). The probe's garbage
  checks warm up first: LuaJIT compiling new paths' traces landed 0.5-3 KB one-off spikes.

- **Shiny auctions:** `L.shiny` from its own dice (`shinyDice`: the seed, the slot, the number;
  not the market's rolls), one in `SHINY` (10): the value x `SHINY_VALUE` (2.5), `SHINY_BIDDERS`
  (2) more bidders, keener; `L.picMon = { species, isShiny = true }` for `env.monPic`'s sixth
  argument; the Hot Auction's score +4.5M (four tiers). The bid record keeps `shiny`; `deliver`
  makes it with `Party.giveMon(..., { toPC = true, fixedPersonality })`, the personality from
  `Au.shinyPersonality(tid, sid, lo, k)` (the game's test: tid ^ sid ^ hi ^ lo < 8) for the player
  as its OT. The GTS uses the same (`deps.shinyPersonality`): `Gx.make(..., shiny)` for the
  stranger's IDs; `Gx.SHINY` (10) for Wonder Trade, a deposit's answer, a listing (`L.shiny`).
- **Pictures:** `env.monPic(sp, x, y, size, a, mon)` asks a bare species for the normal colours
  (`isShiny = false`: no personality or OT ID would read as shiny); with `mon`, its own.

## Slots

`src/slots.lua`: five fixed strips of 30 stops, `REELS` (one Bonus each; wilds on reels 2 to 4 only,
so a line's first symbol is never wild). `LINES` are rows per reel (-1 top, 0 middle, 1 bottom);
1, 5, 10 or 20 are played (`LINE_SETS`), the bet on each (`BETS` ₽10 to ₽1,000, 2026-12-10; a free spin's
`level` kept from before is mapped onto them once, `OLD_BETS`, under the save's `v = 2`), and
`Sl.at(r, stop, row)` reads one.
`Sl.payout(a, b, c, d, e)` counts three, four or five from the left, wilds standing in:
`PAYS[sym].x[n - 2]` × the bet and `.t[n - 2]` tickets per ₽50 bet (a spin's share under a whole ticket is
kept in the save as `bits`, ₽ of bet, and counted with the next win: a ₽10 bet still earns its tickets). Bonus counts anywhere
(`Sl.bonusOn`): `BONUS_PAY[n]` × the whole bet and `FREE[n]` free spins. The return is computed exactly
in the test from each reel's symbol counts: 68.7% lines + 2.1% Bonus + 20.5% free spins = 91.3%;
free spins about 1 spin in 117, the jackpot 1 line in 225,000. A ticket costs about ₽290 of expected
loss whatever the bet, which prices the prizes (halved 2026-12-10: Rare Candy 8 ≈ ₽2.3k, Porygon 100 ≈ ₽29k).

- **The limited prizes:** four at the top of `Sl.prizes()`, made by `Sl.refresh(s, t)` when the local
  day (`deps.day`, the journal's) or the session changes; the window calls it once a second (never
  per frame) and gets the seconds to the next change back. Each slot is picked by a Park-Miller hash of
  the playthrough's seed, the day and the slot (exact in doubles: an FNV product past 2^53 lost its low
  bits and served Doel Deoxys 53 days in 81). Gen 3: a special (`SPECIALS`, unclaimed, a ticket only
  where its game has flags for it), a 10th Anniversary Pokémon (`ANIV`), a Pokémon (`HIGH_MONS`) and
  an item (`HIGH_ITEMS`); the Game Boy games the last two (`HIGH_ITEMS_GB`). Specials and ANIV are
  claimed once per save (`d.claimed[key]`; a ticket also by its ferry flag); the daily two by
  `key@day` (other days' keys dropped at the rebuild). A claimed prize stays in the day's list as
  Claimed.
- **Tickets** set what the game's own distribution sets (the cart's gift scripts, and the harbors'
  checks): Emerald's Eon Ticket `FLAG_ENABLE_SHIP_SOUTHERN_ISLAND` (as `CableClub_EventScript_DistributeEonTicket`),
  Ruby / Sapphire's `FLAG_SYS_HAS_EON_TICKET` (Lilycove's ferry checks the item and it), the Mystic /
  Aurora Tickets and the Old Sea Map `FLAG_ENABLE_SHIP_NAVEL_ROCK` / `_BIRTH_ISLAND` / `_FARAWAY_ISLAND`
  and `FLAG_RECEIVED_*` (Emerald's Mystery Gift scripts; FireRed / LeafGreen's Vermilion harbor checks the
  item and the ship flag). The ticket goes into the Bag.
- **Event Pokémon** are made on a scratch session with the event's trainer (OT, ID, secret ID 0), then
  `Pokemon.replaceMove` for its moves, its item, `metLocation` 0xFF, `metLevel`, `modernFatefulEncounter`
  (the engine's battle lets Mew and Deoxys obey only with it), rerolled until not shiny; into the party
  or the PC, seen and caught in the Pokédex. The data is Serebii's event pages: Aura Mew (Aura, 20078,
  Lv. 10), Mystery Mew (MYSTRY, 06930, Lv. 10), Space Center Deoxys (SPACE C, 00010, Lv. 70), Doel Deoxys
  (DOEL, 28606, Lv. 70), the 10th Anniversary Pokémon (10 ANIV, 00010, Lv. 70; twenty species, moves
  from the ID 00010 list where it was read, else the Bryant Park one's).
- **Ash-Greninja** (2026-12-08, `ashGreninja`): the Sun / Moon Special Demo's, Serebii's event dex page 658:
  OT Ash, ID 131017 (a newer game's six digits are the whole 32-bit ID mod 1,000,000: trainer ID 65481 with
  secret ID 1, `e.sid`; `e.shownId` is what its words show, the summary shows the Gen 3 ID 65481), Lv. 36,
  male (`e.gender`: the personality rerolled until `Pokemon.gender` says so), Battle Bond, a Poké Ball, any
  nature, IVs not fixed (random, as given), no EVs; the Souvenir Ribbon has no Gen 3 equal. Only with
  WoobleDex: the pick skips a special whose species (`speciesOfDex`), moves (`moveNum`: the constants, else
  main.lua's `deps.moveNum` = the engine's `Gen3Compat.moveId`, which knows a mod's moves: Water Shuriken 646,
  Night Slash 355) or Battle Bond (`deps.battleBond` = WoobleDex's `exports.abilities.giveBattleBond`, on its
  released 2026-12-09) the game lacks. `giveBattleBond(mon)` turns its hidden ability to Battle Bond and on;
  refused, nothing is made and the tickets stay (reason `unavailable`). Tests stand in for both through
  `Sl.deps` and dice that vary (the scripted ones roll a personality of 0: female). Driver scratchpad
  `ash_driver.lua`.
- **Names** go through `Sl.titled` ("PP MAX" -> "PP Max": PP, TM, HM, X and words with a digit kept).

- **A spin:** `Sl.spin(s, level, lines)` takes the bet × the lines and draws the five stops at once (`Sl.rng`, else
  `love.math.random`); the reels' stopping is only shown. The win is held until `Sl.collect(s)`
  (when the last reel lands, or the window closes), so the menu bar's money doesn't give it away.
  `result.won[l]`, `count[l]`, `sym[l]` describe each line; every line's distribution is the
  middle's (each reel's stop is uniform), so the return is the same on any number of lines.
- **Free spins:** `d.free = { left, level, lines, total }` in the save (`Sl.freeState()`), so they
  rewind with the money and carry on if the window closes. `Sl.spin` then ignores its arguments, charges
  nothing and multiplies by `FREE_MULT`; `Sl.collect` adds up `total` and ends them on the last.
- **Prizes:** `Sl.prizes()` (TMs named with their move, `Pokemon.moveFromTmItem`), `Sl.redeem`
  (`Bag.add`, or `Party.giveMonToPlayer` at `10 + 3 × badges`); the tickets come off only after.
- **Kept:** `mod.save` "slots" (`tickets`, `stats`). Tests swap `Sl.store` and script `Sl.rng`.
- **The symbols' pictures:** an item's or a Pokémon's from the game, the R and the Bonus coin drawn, and three
  drawn by the window itself (`SYMBOLS[i].art`: "cherry", "gem", "seven"; `art()` in the window, plain
  polygons and circles, no table made) so every symbol has its own shape and colour on every game: four Balls
  in a row were hard to tell apart, and on a Game Boy game without an imported Gen 3 cart they were four tiles.
  `symbol()` holds the theme (`K.themeHold`): a symbol's white stays white in the Dark themes.
- **The lines' tags** (2026-12-03): `TAG` (made once) gives each line a side, a row and a place among that row's
  tags: the lines starting on a row go left and right in turn, a left tag beside the row its line starts on, a
  right one beside the row it ends on. `drawTags` lights the lines played in `LINE_C`, `lineFrom` runs a line
  from its tag. They need `ch / TAG.n >= 4.2` units each (`mv.tags`; the reels give up `TAG_W + 4.4` a side):
  no room, no tags, and the lines run edge to edge as before.
- **The sign, the readouts:** `drawLogo`'s plate is three `K.slant`s (a gold rim, the red, a lighter top half)
  with bulbs along both long edges, every third lit and stepping (faster while spinning, all flashing on a
  win). `roll()` eases the Balance and the Bet shown to their values (`mv.bal`, `mv.betN`; at once in the
  Retro themes); Win counts as before. The Slots / Prizes switch and the lines' chips are `K.tabTrack`
  (the old glass switch and gold chip where it returns false: the Retro themes).
- **The show** (`src/apps/slots.lua`): `drawMachine` lays out ladder | reels | spin, or stacks them under
  170 units wide. `st.teaseFrom` (two Bonus down) holds the later reels back `TEASE` seconds each with
  rising `SE_NOTE_*`. `celebrate` picks a `TIERS` row by × everything bet: under 36 coins the win shows
  above the reels (`drawLogo`), else across the window (`drawBigBack` / `drawBigFront`, the coins
  between them so the words stay clear). `winCell` lights the symbols, `shownLine` then cycles the
  winning lines. `st.nextAt` is when free spins or Auto spin again, after the banner and the
  `st.intro` / `st.outro` cards. `glow` is one kept additive mesh, nothing without meshes (headless).
  Sounds queue with `seLater` (the engine plays one at a time). Coins, confetti and flying tickets come
  from a fixed pool of `PARTICLES` records.
- **Its sounds, made ahead:** the engine makes a sound from the game's music data the first time
  it's played (`Audio.playSe` -> `bake_se`: 8 to 45 ms in FireRed, `SE_APPLAUSE` the longest), then
  keeps it (`Audio._seRaw`, least recently used dropped past `SE_RAW_MAX_FRAMES`, about 34 s of sound).
  The tease's eight `SE_NOTE_*`, one every 0.17 s, each dropped a frame or two of the rolling reel the
  first time (a second tease: 0.0 ms each). The window queues every sound it plays as it opens
  (`SOUNDS`, through `env.prewarm` -> `Sh.prewarm` -> the engine's `Audio.prewarmSe`, made a little
  each frame by `Warm.step`'s 2 ms; a lower number first): the spin's and the tease's (2), the wins'
  (3), the rest (4). Half a second after opening, 15 of its 21 are made and the first tease plays
  every note in under 0.1 ms. Not at load: they come to about 31 s of sound, nearly all of the
  engine's store, and would push the field's sounds out. The desktop test checks every `"SE_..."` the
  window names is queued.

## The Casino

The app that was Rocket Slots (2026-12-04), R//OCKET.EXE since 2026-12-18 (the owner's spec: a Team Rocket
terminal). Its id is still `slots`, so the player's arrangement, the App Store's removed list and Kanto Gear's
`woob_slots` tile carry over. The games' names changed with it (on 2026-12-18 Grinder Reels, Rocket Roulette,
Executive 21, Backroom Hold 'Em, Rapidash Racing, Pit Cage; on 2026-12-19, with their hosts, Volt Switch Slots,
Rapid Spin, Murder's Count, Midnight Masquerade, Flame Body Derby, Bone Club; the Prize Vault), the keys and save
names did not; the names are brands and stay in English in every language. One window, `src/apps/casino.lua`: a lobby of games and the game
chosen, hosted inside it.

- **The host.** `env.casinoGames[id]` are the games' window factories (`slots` the old Slots window; the tables'
  `src/apps/casino_<id>.lua`; `prizes` and `cage`), `Cs.GAMES` the lobby's order; a game is listed when its window
  and its model (`Cs[id]`) are both there. A game is an ordinary app window (`draw / input / tap / scroll / pointer /
  hints / close`), made when it's opened (`open(id, back, arg)`: `ctx.casinoArg` is `arg` while it's made, so the
  Cage can open at its Ledger) and closed (`sub.close()`) when the player goes back. The host draws the stage (the
  game's `look`, a `Ck.STAGE`), the head (`drawHead`: a gunmetal bar with `Ck.hazard` trim; the way out at its
  left, `[< EXIT]` in the lobby (hit 9105: `ctx.closeWindow`, else `ctx.done`) or `[< LOBBY]` in a game (9100), then
  `Ck.emblem` in the lobby, the title, ROCKET CASINO in the lobby and a blinking LIVE while the game's `live()` says a
  round is on; at the right the R-Chips rolling in amber and the Rocket Tickets -- never the Pokédollars, which WoobOS
  shows by its clock) and hands the body under it to the game's `draw`. The window has `ownTitle`: the desktop and
  WoobPad draw no title strip or close button over it, and its body starts under the menu bar (desktop.lua's
  `drawWindow`; any window can ask for it). Volt Switch Slots has `ownHead`: it gets the whole body, leaves the way
  back's width at its head's left (`ctx.casinoWayW`), and the host draws `[< LOBBY]` there. A `B` the game returns false for goes back to
  the lobby; the lobby's `B` closes the app. Hit args 9000..9199 are the host's (`9000 + i` a game's row, 9100 the
  way back, 9101 the Prize Vault, 9102 PLAY, 9103 the Cage, 9104 the Ledger). The lobby's buttons: Up / Down (and
  Left / Right) turn the directory round, A plays, START the Prize Vault, SELECT the Cage, R the Ledger; a tap on a
  row chooses it and a second tap opens it. `ctx.resume.state = { game, tab }` opens at a game (a notification of
  the Cage's: `{ game = "cage", tab = "held" }`).
- **R-Chips** (2026-12-18; the owner: the tables shouldn't reach the player's whole wallet). Every table plays in
  chips: `Cs.money / take / pay` are the chip wallet (`Cs.data().chips`, in mod.save "casino", so it rewinds with
  the save; at most `Cs.MAX_CHIPS`), `Cs.cash / takeCash / payCash` the Pokédollars (the engine's `Prize.apply`,
  so a full wallet's rest goes to the Bank; the port's on the Game Boy games). `Cs.RATE` 10 (one chip = ₽10, an
  even number so nothing rounds), `Cs.buyIn(s, yen)`, `Cs.cashOut(s, chips)` keeping `Cs.CUT` (5%, rounded in the
  house's favour), `Cs.cashFor(chips)`. Volt Switch Slots' wallet is the same chips (`Sl.wallet`, handed over by both
  mains once `Cs` is made). Old saves move once, at the rate (`Cs.data()`'s `v`, `moveToChips`; Slots' `v = 3`):
  each game's counts divided by ten, Hold'em's seat (`stack`, `pot`, `bought`) rounded up to whole chips, a
  Blackjack stake still held from before (`open`) kept as `openYen` and given back in Pokédollars.
- **The Cage** (2026-12-18): the exchange, a hosted window like the Prize Vault (`env.casinoGames.cage`,
  `src/apps/casino_cage.lua`; not one of `Cs.GAMES`). Model `src/cage.lua` (`Cg`, `env.cage`, `X._test.cage`):
  `buy / sell` over `Cs.buyIn / cashOut`; valuables per generation (`VALUABLES`: the Bag's sell-only items, at
  `Cg.VALUABLE` 60% of the Mart's price, `trade`); pawns (`Cg.pawn`: up to `Cg.SLOTS` six, held `Cg.HOLD` seven
  days of real time, kept in `Cs.data().pawns` with the Pokémon itself, as the GTS keeps a deposit, through the
  GTS's rules (`Gx.canSend`) and its take-out / place; priced by R-Bay's market, `Au.valueOf(sp, ivs, shiny)`;
  bought back for `Cg.FEE` 10% more, in chips or Pokédollars, `buyBack`; `Cg.settle(now)` from the shell's
  once-a-second tick and `save.loaded`: the day-before notification once, then gone, with a ledger entry; the
  notification kind `cage`, its own switch under Settings > Notifications). The window: Persian's portrait (PMD
  SpriteCollab's 53, `assets/pmd/53p.png`, `Ck.portrait`) in a teller's window over a brass counter, the face
  changing with what's said (`st.say`, made in actions only; it rests after `FACE_T`), four tabs on a dark track
  of its own: Cash (the two wallets, a stepper, Buy R-Chips / Cash Out / Cash Out All, scaled up when there's
  room), Valuables (a list and a velvet tray), Pawn (party / Boxes, a lit stand with the appraisal, A twice to
  pawn; the held view's six stalls with claim tickets and both prices), Ledger. Beside the tabs when the window is
  wide, a strip above them when it's narrow or upright. Words `cage.*`. Its checks: `tests/casino/cage.lua`.
- **The Ledger**: `Cs.log(kind, game, chips, extra)` (`buy / cash / round / trade / pawn / redeem / forfeit /
  prize`; `extra` the Pokédollars, tickets, a name, a dex number, a count) into `Cs.data().ledger`, newest first,
  `Cs.LEDGER` (50) kept; `Cs.ledger()`. `Cs.record` logs each round's net, Slots' collect, the Cage its moves, the
  Prize Vault a prize. The Cage's Ledger tab and the lobby's feed are views of it: nothing is made up, an empty one
  says so.
- **The Prize Vault** (2026-12-10 as the Prize Center; it was Rocket Slots' Prizes tab): `src/apps/casino_prizes.lua`,
  a game window like the tables (`env.casinoGames.prizes`, `Ck.STAGE.prizes`) but not one of `Cs.GAMES`. Its ways
  in: START in the lobby, the Prize Vault button by the ticker, and the lobby's prize drop (both 9101); Volt
  Switch Slots' L / R and head button went to it until 2026-12-23 (the owner took them out). The host's `open(id,
  back)`: opened from another screen, `back` is that one and `leave()` reopens it (the Dojo's B goes back to the
  Vault, its way-out button says VAULT: `BACK_KEY`); nothing opens while a game's `live()` says a round is on. The window (2026-12-19, a vault): a steel wall of lit alcoves (`CELL +
  i`, the price on a tag under each, the limited ones in crimson velvet first, claimed ones ticked), the ticket
  counter's drums rolling, the vault's round door swinging open on the chosen prize under a glass bell, its card
  (`REDEEM`), and Gholdengo (`gholdengo`, host kit words `host.prizes.*`) on its coins: a remark by what's under the
  cursor once the pad rests, a hop and coins at a redeem, a head-shake at a refusal (Redeem is never dead: it says
  why). A tap on a prize only chooses it; only Redeem (or A) redeems -- a second tap bought by mistake while
  browsing. L / R page the wall. It opens on the dearest prize the tickets reach. Redeeming is `Sl.redeem`. Its
  checks: `tests/casino/prizes.lua`.
- **The drum by touch** (`L.pointer`, `L.wheel`; the host's `W.pointer` is `lobbyPointer` while no game is open): a drag
  turns `mv.disp` itself (`mv.hold`, a row every `mv.dstep`), a release picks the game its speed would reach (`FLICK`
  seconds of it, `LONGEST` rows at most) and runs there (`mv.left`, `glide`). `st.cursor` changes only on the release,
  so the monitor and its host change once, not at every row passed. A press that never moved is still a tap; one that
  catches a turning drum isn't. The row of six buttons (upright, small) has nothing to turn: it shows them all.
- **The lobby** (`src/apps/casino_lobby.lua`, `env.casinoLobby`, made by the host: `L.draw`, `L.refresh`,
  `L.moved`; rewritten 2026-12-18 as the terminal). Three zones sized from the body: the directory (a drum of the
  six names, the chosen in a crimson band in the middle, the rest dimmer, smaller and indented the farther they
  are; `mv.disp` eases to the cursor the short way round and the rows are drawn at `d` and `d ± n` so it wraps
  without a jump), the monitor (the game's scene, `PIC[id](p, clock, hot)`, the same six scenes the doors had,
  drawn larger: `FRAME[id]` is the part of each scene's box shown, as they kept room for words the monitor
  doesn't need; a name band over it, a flick through black on a move, brackets; a strip with the tag (`drawTag`:
  what's on there now), the least stake (`least[id]`, Hold'em's buy-in) and PLAY), and the feed (`drawFeed`: the
  last ledger entries, signed chips green / crimson, tickets gold; LEDGER; the prize drop under it when there's
  room: the dearest of the day's limited prizes, else the dearest prize, with the time to midnight, when
  `Sl.refresh` changes them, remade once a second by `dropTick`). Upright: the monitor over the directory, the
  feed under them if it has room; narrow (the Kanto Gear panel): the directory and the monitor. The ticker row at
  the foot: Meowth ("52") in a box, the LED band, The Cage and Prize Vault buttons. The ticker's lines (`news`),
  the tags' facts, the feed and the drop are made in `L.refresh` (when the lobby opens and when a game is left),
  never per frame; the ticker measures them once and scrolls.
- **The look** (2026-12-18, the owner's spec; every theme): `Ck.ROCKET` (obsidian, gunmetal, slate, Rocket
  crimson, amber, green, ash, off-white), held in every theme. `Ck.chamfer(b, cut, fill, a, line, la)` (45°
  corners, one convex polygon), `Ck.brackets`, `Ck.grid`, `Ck.bars`, `Ck.hazard` (amber stripes through
  `intersectScissor`), `Ck.emblem`. `Ck.stage` is the ground for every game: gunmetal to obsidian mixed with the
  game's own `look`, a faint grid, two glows (the 2026-12-04 pattern, stripes and specks are gone).
  `Ck.money / moneyW / chips` draw R-Chips (a small chip and the number), `Ck.cash / cashW` Pokédollars. The
  tables' own felt, cards, wheel, reels and rings are as they were (2026-12-04): the host sets the game's colour as
  the accent (`Ck.accent(look)`: `look.tint`); `Ck.plate` / `Ck.label` / `Ck.labelW` (slanted two-tone plates),
  `Ck.tabs` (`K.tabTrack`), `Ck.chosen` (a wash of the accent, `K.slash`, `K.shine`), `Ck.button`'s light when
  focused, `Ck.result` a slanted band sliding in. Where the accent is near the ground's own colour (Blackjack's
  green felt, Roulette's red numbers) a table lights its chosen thing in white instead.
- **What the tables share** (`src/casino.lua`, `Cs`, `env.casino`): the wallets (above), the dice (`Cs.rng(n)`,
  `Cs.random()`: tests swap them), cards (1..52, `Cs.rankOf` 2..14, `Cs.suitOf`, `Cs.shuffle(deck, packs)`), the
  counts (`Cs.record(game, staked, paid)` into `mod.save` "casino" `stats[game] = { plays, staked, won, best }`, in
  chips), the species (`Cs.speciesOf(dex)` / `nameOf` / `has`, cut to the game's Pokédex by `deps.maxDex`). A
  table's model is `src/casino/<id>.lua`, `return function(Cs, deps)`, made by `Cs` itself through `deps.load` and
  kept as `Cs.<id>`.
- **The bets** (in R-Chips since 2026-12-18: the Pokédollar amounts of 2026-12-10 divided by ten): `Cs.CHIPS` 1 /
  5 / 10 / 50 / 100 / 500 / 1,000 (roulette's tiles, the chips' colours in `Ck`'s `CHIP`); Murder's Count's, the
  race's and Bone Club's `STAKES` 1 .. 5,000; Volt Switch Slots' `BETS` 1 .. 100 a line; Hold'em's tables 1 / 2, 5 / 10,
  25 / 50 and 100 / 200 (the ₽5 / ₽10 table became 1 / 2: half a chip can't be bet). The windows start a round at
  the stake they used to (roulette's chip 3, the racing / fights stepper's 7, Slots' bet 3).
- **Tickets from every table**: `Cs.record` gives Rocket Tickets for a long shot (`Cs.ticketsFor`: a win of
  ten times the stake or more, 1 per 100 R-Chips staked; thirty times or more, 2), through `Sl.addTickets`. Worth
  less than each game's edge at those odds (a roulette number: 1 in 37 for 2 a 100 chips, about 1.6% of the stake
  at a ticket's ₽290; the wheel keeps 2.7%), so no bet is worth making for the tickets alone.
- **Money and time.** A stake is taken when a round starts; a result shown later than it's decided is held in
  the model and paid by its `collect(s)` when the window has shown it (as `Sl.collect`), so the head's balance
  doesn't tell; `settle(s)` from the window's `close` pays a round closed midway. A game saved mid-round (the
  Kanto Gear panel leaves the game running) calls `Cs.settleAll(s, save)` on `save.writing` (both mains): each
  model's `bank(s)` pays a round already decided now, and its `collect` then hands back the same and pays nothing
  again; a Blackjack hand still in play keeps its stake in the save (`Cs.hold`), given back when that save is
  loaded with no hand in memory (`Cs.void`); Hold'em's save keeps the chips in the pot too (`pot`), given back on
  such a load. On Gen 3 the save table is made from the session before the event, so `settleAll` sets its
  `money` again. Never on `save.loaded`: a round still in memory then is the last session's.
- **The shared drawing** (`src/apps/casino_kit.lua`, `Ck`, made once and kept as `env.ck`): the stage and its
  lights, glass, felt, chips by value, playing cards (suits are shapes: the fonts have none) turning over, the
  stake's stepper, buttons, the gold focus ring, the result's banner, a pool of coins, and the sprites.
- **The sprites.** Bone Club's and Flame Body Derby's Pokémon, the tables' hosts, Midnight Masquerade's guests,
  Meowth, Persian and Gholdengo are PMD SpriteCollab's (CC BY-NC 4.0; the
  owner's checkout at `GitHub/SpriteCollab`). `tools/build_pmd.py [checkout]` cuts one row (facing right) of
  Idle / Walk / Attack / Hurt / Sleep / Charge / Hop for each fighter in its `FIGHTERS` and Idle / Walk / Hop
  for Rapidash and Ponyta and their shiny coats, trims each row to what's drawn, stacks them into
  `assets/pmd/<key>.png` (69 sheets, 388 KB) and writes `src/pmd_data.lua` (each animation's place, frame size,
  durations in 1/60 s, the frame's corner from the Pokémon's middle, the Attack's hit frame; the ground under
  it from the sheet's shadow) and `docs/sprite-credits.md` (who drew each, from the checkout's tracker).
  `src/pmd_art.lua` (`env.pmd`) loads a sheet the first time it's asked for and lets them go when the Casino
  closes. `Ck.sprite(key, anim, t, cx, foot, px, flip, a)` draws a frame at whole screen pixels, its ground
  point at `cx, foot`; false without the sheet (headless), where a window draws `env.monIcon`. A sheet each on
  purpose (the owner, 2026-12-04): two atlas pages were tried (345 KB, fewer files) and dropped, as a whole
  2048-wide page sat in video memory (about 10 MB) for a few sprites on screen. A new fighter:
  its number in `FIGHTERS`, its stats and types in `src/casino/fighters.lua`, run the tool.
- **Rapid Spin** (`src/casino/roulette.lua`, `Ro`): `Ro.SPOTS` 1..49 (1..37 the numbers 0..36 at 35 to 1,
  38..43 red / black / odd / even / low / high at 1 to 1, 44..46 the dozens and 47..49 the columns at 2 to 1;
  zero in no outside bet), every spot's return exactly 36/37 (the test walks the 37 pockets). 5,000 R-Chips a spot,
  20,000 a table. `Ro.spin(s, bets)` takes the stake and draws `Cs.rng(37) - 1`; `Ro.collect` pays and
  keeps `Ro.history` (twelve, memory). The window keeps the bets (they stay for the next spin), finds the
  pad's next item by where things are drawn (so one rule serves every layout), and lets the wheel take the
  small body over while it spins. Hit args `W.HIT`.
- **Murder's Count** (`src/casino/blackjack.lua`, `Bj`): a two-deck shoe dealt down to its cut card (`Bj.CUT` 78)
  and shuffled before the next deal; `Bj.sit()` (the window, as it opens) a fresh shoe with 0..`Bj.BURN` cards already
  dealt from it, so the count starts anywhere and is true; `Bj.count()` the Hi-Lo running count of every card seen
  (2-6 +1, 7-9 0, ten-cards and Aces -1; the hole card once it's turned), `S.countFrom` the count before a round's
  cards. The window's Murkrows (`W.flock`) are the count the table shows (each card as it turns): eight at 0, one
  more for each +1, clamped to the rafter's 24 perches. The dealer stands on every
  17 and peeks under an Ace or a ten-card, a blackjack pays 3 to 2 (rounded down), double on any first two
  cards (after a split too), one split of equal ranks (split Aces one card each; 21 there pays 1 to 1), 21
  stands by itself. The dealer's play is decided when the last hand is done (phase "dealer"); the window turns
  the cards and then collects. `Bj.stacked` puts cards on top of the next shoe (tests). Basic strategy returns
  99.65% over 200,000 hands (the test's own count).
- **Midnight Masquerade** (`src/casino/holdem.lua`, `Hd`): four seats (1 the player), `Hd.TABLES` (four; the smallest
  table first since 2026-12-10, so a seat kept before it is moved one along once: the save's `v = 2`), the stack in the
  save while seated (`Cs.data().holdem = { table, stack, bought }`, rewritten whenever the player's chips
  move), `Hd.leave` pays it back and records the sitting once. No-limit rules with side pots, a short all-in
  that doesn't reopen the betting, ties split with the odd chips from the button's left; the rake 5% of a pot
  that saw a flop, at most three big blinds. `Hd.evaluate(cards, n)` scores 5..7 cards without garbage
  (checked against a second evaluator and the known seven-card odds). Opponents (`careful / steady / loose /
  wild`, fourteen names): Chen's count before the flop, forty deals against random hands after it weighed
  against the pot odds, their style on top; replaced when broke or past five buy-ins. `Hd.step()` is one
  opponent's action or the next street, called by the window on a timer. `Hd.settle` folds an open hand (an
  all-in one is played out) and leaves the stack in the save: the next visit offers Carry on or Leave Table.
  The file turns the JIT off for itself (`jit.off(true, true)`): the tests' 32-bit LuaJIT kept retrying
  traces through the opponents' code, and interpreted it plays 5,000 hands a second. `Hd._test` holds the
  tests' seams. A careful player beats this table by about 9 big blinds a hundred hands.
- **Flame Body Derby** (`src/casino/race.lua`, `Rc`): `STABLE` of twelve named racers (a coat "78" / "78s" /
  "77" / "77s", a class, a style, a consistency), six a race over 400 m in 0.1 s steps: a pack until 60% (the
  leader in the wind, the rest towed), then front-runners fade and closers kick; gusts, and once a second a
  chance to stumble, burst, be boxed in or charge late. Odds from 600 runs of the field (`0.88 / chance`,
  1.1 to 60, to a tenth; one win and two places counted in beforehand so no chance is zero), made a few runs
  a frame (`Rc.draft` / `Rc.prepare(n, seconds)`: 600 runs are about 40 ms). `Rc.bet` runs the race into
  reused arrays (every position at every step, the events, the commentary's cues); the window plays it back.
  Win and Place both return about 88%. `Cs.data().race.n` is the race's number.
- **Bone Club** (`src/casino/fight.lua`, `Fi`; data `src/casino/fighters.lua`): the roster is every
  `F.STATS` number with a sprite that the game has. A fighter: level-50 stats from its base stats and six IVs
  (rolled in tiers so the star grades spread). A bout in seconds: each attacks on its own rhythm (Speed), with
  its better side through its best type against the other's (same-type bonus, the chart; a Normal hit, then a
  typeless "scrap", when its types do nothing), damage scaled per bout so it lasts about 21 s. The wildcards
  are in the one simulation, each scaled by how lopsided the bout is (`lop`): the favourite naps, idles or
  shows off (the other's hits come quicker, can't be dodged, the first a sure critical, each at least 5 to 8%
  of its HP), a second wind under 35% HP, lucky criticals, slips, stage fright, the crowd's lift; Slaking
  loafs, Snorlax naps, Magikarp splashes and flails, Wobbuffet hits back. Odds from 800 runs on a generator of
  their own seeded by the matchup (`0.92 / chance`, 1.05 to 25); the card is a close fight, a clear favourite
  and a long shot. Both sides return about 92 to 93%. `Fi.bet(s, slot, side, stake)` records the timeline the
  window plays; captions are made in the window when the bet is placed.
- **The hosts** (2026-12-19). `src/apps/casino_host.lua` (`env.casinoHs`, made by the host window -- not `env.host`,
  which is the Game Boy games' screen host): `Hs.new{ key, words, name, idle }`, a line a variant of
  `"<words>.<event>.<n>"` never one of the last three, made in actions (`Hs.pick` / `say`: `T.f`) and put up by
  `Hs.show` / `later` / `step`, drawn by `Hs.sprite` (on its shadow, bobbing as it talks), `Hs.spot`, `Hs.cam` (the
  face framed) and `Hs.bubble` (the gunmetal panel with a crimson name tab and three voice bars, the words wiped in).
  The hosts' variants use dice of their own, never a table's. Honchkrow and the loft of Murkrows
  (`casino_blackjack.lua`), Marowak's ringside desk (`casino_fight.lua`: a whole bout's lines made at the bet, a
  face each), Hitmontop's stage under the wheel (`casino_roulette.lua`: the result's line made at the spin),
  Meowscarada and fourteen Pokémon guests by style (`casino_holdem.lua`: `holdem.say.<style>.<event>.<n>`, faces by
  what they do, never a word about their cards), Passimian and Cinderace's booth (`casino_race.lua`).
- **The cheer** (Flame Body Derby). The race has its own dice: a seed drawn at the bet, a generator per lane;
  `Rc.cheer(s, t)` runs it again from the seed with every cheer so far (before `t` the same, after it new), three
  a race. In a stumble of its own it ends the stumble, in the final stretch (p >= 0.75) a burst of +0.3% for
  1.2 s, elsewhere +0.12% for 1 s, within 2 s of the last a distraction of -2% for 1 s. Tuned on seeded bots: a
  well-timed cheerer wins about 8% more often and gets about 96% back on Win bets (89% quiet); back to back about
  9% less often. A cheers in the race, START skips.
- **Rotom's tricks** (Volt Switch Slots). A spin's result carries `grid0` (the reels) and `grid` (after its event);
  pays count on the grid. At most one event a spin, from `Sl.eventRng` (never `Sl.rng`: scripted tests still
  take five stops a spin), a roll of 10,000 in bands by the lines played, twice as wide in free spins; kept state
  (`charge`, `heat`, `cold`) in the "slots" save. Nudge, Overcharge (one of the six upper symbols x2 for 10 spins),
  Volt Switch (a free respin, a middle reel wild), Mow (after a loss, 1-3 lines spun again), Wash (a line one or two
  short of three in a row), Hot Streak (4 spins, x2 rising to x5), Tailwind (after a loss, cherries and Poké Balls
  blown off, up to 3 gusts), Cold Storage (Wilds and Rotoms frozen 3 spins). The base game is still exactly 95.9%;
  with the events about 99.8% (40 million seeded spins a line count). `Sl.forceEvent(kind)` for tests and drivers.
  Rotom as an actor and each form's event: `src/apps/slots_rotom.lua` (`env.slotsRotom`).
- **Meowth's tour** (`src/apps/casino_tour.lua`, `env.casinoTour`): the first time the lobby is drawn (Settings
  `casinoTourSeen`, marked as it starts), and when Meowth's box in the ticker (9106) or L is pressed. The lobby
  records where each part was drawn (`L.geo`: games, feed, cage, vault, meowth); the tour dims the body around the
  part, traces a border round it and walks Meowth (`meowth`, words `host.tour.*`) there; a part not on screen is
  passed over. A / a tap the next line, B ends it. Tests and drivers keep it off: `env.casinoTourSeen` /
  `env.casinoTourMark` stand in for Settings.
- **Meowth's gifts** (`Cs.welcome` / `Cs.daily` in src/casino.lua; `d.welcomed`, `d.giftDay` in the Casino's save, so
  they rewind with it; the Ledger's kind `"gift"`, its game `"welcome"` / `"daily"`): the first tour (`tour.start(true)`,
  in a save never welcomed) has a `gift` stop before the goodbye that lights the head's R-Chips (`st.chipsR`, set by
  `drawHead`) and pays `Cs.WELCOME` (500) as its line shows; B on that tour goes to it, and `W.close` mid-tour pays it
  quietly (`tour.close`). A tour asked for again has no gift stop. Otherwise the lobby's first draw on a calendar day
  (the device's: `Cs.dayOf`) pays `Cs.DAILY` (100; the welcome's day counts as given): Meowth says it in the monitor
  host's place (`L.geo.say`; `st.meowthSays` keeps that host quiet), coins out of his box, nothing held up.
  `env.casinoGifts = false` turns both off: desktop_test, the probe and the showcase (the player's own save beside them).
- **The Dojo** (2026-12-23; `src/dojo.lua` Dj = `env.dojo`, window `src/apps/casino_dojo.lua` = `casinoGames.dojo`,
  not a door: `ctx.casinoOpen("dojo")` from the Vault (its plate, hit 5902, or SELECT), B back to it). Dj trains a party
  Pokémon's effort for R-Chips: `PER_EV` 50 a point, packs +10 / +50 / "max", `CAP` 252 a stat, `TOTAL` 510 on Gen 3
  (`mon.evs`), none on the Game Boy games, where a stat's points are `floor(sqrt(statExp))` and training sets
  `statExp = points^2` (the level-100 share of a stat is the same as that many EVs); `RESET` 2,500 to put all back.
  After either, the stats are made again (Gen 3 `Pokemon.applyStats`; Game Boy `deps.refresh` = `Port.restat`) with
  the HP missing kept the same, then `Bx.forget`. The Ledger's kind `"dojo"`, its game `"train"` / `"reset"`, the
  name and the points (`n`); the Cage's Ledger and the lobby's feed show it. The window: a hall (`drawHall`: plank wall,
  shoji, a scroll, Team Rocket's banner, the beam with lanterns, tatami), the bag on a chain swinging on a spring
  (`mv.ang / vel`, `strike`: LÖVE turns clockwise, so a blow from the left is a negative turn), the trainee its Bone
  Club fighter's sprite where there is one (`Cs.dexOf` -> key, its Attack played from the blow on each punch), else
  `env.monPic`; Hitmonchan (`assets/pmd/hitmonchan.png`, the host kit) right of the bag, his Uppercut thrown into it on
  a reset. A set is `punchesFor(n)` punches `GAP` apart, the points flying off in a fixed float pool, the bar filling
  with them; the rest after the Cage: wide, a booth (the hall in a brass frame under a SENSEI sign, the line in a panel with
  his face), upright, the hall on top with the line in it; the party's cubbies, the stats' pane (Reset its last row),
  the stand (the effort gauge, `gauge`: arcs per stat; the packs' track; the button acting on the chosen row; Reset
  armed for `ARM_T`). Hits 6000.. (party 6001.., rows 6101.., packs 6201.. choose, the button 6250, Reset's row 6300,
  Hitmonchan and his sign 6301). One whole-pixel scale
  for both sprites and the bag, from the hall's height and width. Tests `tests/casino/dojo.lua` (the model on Gen 3
  and on a Gen 2 stand-in, the window); preview scratchpad `casino_scn/dojo.lua` (`scn.dojo`).
- **The lobby runs interpreted** (`jit.off` for its chunk, as Midnight Masquerade's window): its six live scenes
  kept the JIT recording traces it couldn't finish, up to 6 KB a frame in bursts on the Kanto Gear panel
  (pad_test's `PAD_KB=1` prints its readings).
- **Tests**: `tests/casino_test.lua [game] [part]` (the shared pieces, the lobby, then
  `tests/casino/<part>.lua` for each table, a chunk returning `function(H)` over the harness the file's header
  describes). Without the engine: the scratchpad's `casinoshot/` (`CASINO_SCN=<scenario file> lovec
  casinoshot`) plays the real windows over the real kit with a stand-in wallet and saves PNGs.

## PC Games

The app appears only when the PC Games mod (`pc_solitaire`) is on. `src/pcgames.lua` calls its public
`exports.openGames(game)` with `Stack.push` stood in for during that one call, and keeps the layer
(`draw` / `handleInput` / `update`) instead of letting it reach the stack; anything else it pushes
goes through untouched, so a future change of shape falls back to it opening over the desktop. Its
`Stack.pop("pc_solitaire")` is watched only while its own code runs, which is how we learn it closed.

- **Closing:** it has no way to be closed from outside, so closing the window keeps the layer and the
  next open carries on; `H.reset()` at `game.ready`, when the mod forgets its own. While it's kept,
  that mod's other ways in (the Kanto Gear app; the PC menu with the desktop off) do nothing.
- **The picture:** drawn 240 x 160 into a canvas and shown at a whole number of screen pixels.
  `g.setCanvas(target)` comes before `g.pop()`: restoring the scissor with the picture still bound
  works it out for the wrong target's height and clips the top and bottom of the screen.
- **Buttons:** the real ones only, handed straight to it, as when it opens on its own.
- **The whole screen:** `win.fullscreen = true` gives a window `L.screen` as its body, with no toolbar
  and no menu bar. The window draws its own way out (a `"winclose"` hit), shown on `win.pointer`.

## GTS

`src/gts.lua` (Gx): Wonder Trade and the Global Trade Station with made-up Trainers (`STRANGERS`:
a name of seven letters at most, a home region, a gender; each trade a fresh 32-bit OT ID that is
never the player's).

- **Their Pokémon:** `Gx.make` builds it the way the engine's NPC trades do (`Trade.createTradeMon`):
  `Party.giveMon` on a throwaway session (the real party and Pokédex untouched), then the OT name,
  ID, gender, `metLocation = 0xFE`, sometimes a held item, `applyStats`. `Pokemon.isTradedMon` is then
  true: the game's 1.5x EXP and badge obedience apply on their own.
- **The rules:** `Gx.canSend` asks the game's `Trade.canTradeSelectedMon` (a box Pokémon through a
  two-Pokémon stand-in party; the National Pokédex check only on FireRed / LeafGreen, whose rule it
  is), plus our own: an Egg, a mail holder, the last Pokémon that can battle stay. What may come in:
  `Gx.allowed` (Kanto's 151 on FRLG without the National Pokédex).
- **The swap:** a party slot through `Trade.tradeMons` (mail, friendship 70, the Pokédex); a box cell
  by hand (healed, the Pokédex); `Trade.noteLinkTrade` counts it.
- **Wonder Trade:** a tier by weight (45 / 30 / 15 / 8 / 1.5 / 0.5 %), a species from R-Bay's pools
  (`Au.pools`, `Au.tierOf`, `Au.minLevel`), the level within 5 of yours.
- **Your deposit:** the Pokémon itself kept in `mod.save` "gts".deposit while posted. `matchAt` from
  the ask's fairness (the tier rank asked minus given, +1 for each ten levels past the first ten the ask is above it, the range's or
  the species' own least level): within an
  hour, within four, a 30% chance within six, or never. `Gx.settle` (the shell's tick,
  `save.loaded`) makes the stranger's Pokémon when it's time (a "gts" notification);
  `Gx.collect` places it.
- **Listings:** ten per half hour from the save's seed (R-Bay's `Au.seedOf`), up to 40% asking for a species
  the player owns; `done` keys per window. Each is fair both ways (`listing`): the ask's level range is the offer's own ten levels
  (`bandOf`; "any" only for an offer of Lv. 10 or less), its tier the offer's, or one less a quarter of the time; the
  offer is near the owned one's level, else near the party's highest. Made once from the party and boxes as they are
  and kept in the save (`d.offers`), so a catch doesn't change them.
- **Trade evolution:** `Gx.evolveTarget` (`Evolution.tradeTarget`), then the window's reveal opens
  `Gx.openEvolution` (the game's `EvolutionScene`) through `ctx.over` and comes back via `ctx.resume`.
- **Tests** swap `Gx.store`, `Gx.rng`, `Gx.now`; the probe scripts `Gx.rng` for a legendary and a
  Kadabra (its evolution scene in the engine).

## WoobPad

WoobPad is `src/desktop.lua` again: `main.lua` makes a second desktop with `deps.device = "pad"`
(the same deps through a metatable), opened from the START menu anywhere. `src/shell.lua` keeps
one host open at a time: `Sh.host()` is the desktop, the pad or the full-screen host, and the
layer, `render.hud` (`Sh.frame`), `input.pointer` (`Sh.pointer`) and `input.wheel` go to whichever
is up.

- **The row:** the `ui.start_menu.items` hook (`Sh.startRows`) puts `{ id = "woob_watch", label =
  T("watch.start") ("WOOBPAD"), onSelect }` in the `pokenav` row's place (Ruby / Sapphire / Emerald:
  the Map, Phone, Condition and Ribbons apps do its jobs), else
  under BAG, where it would be (FireRed / LeafGreen, and before the PokéNav is got), only in a menu with
  SAVE (not a link room's or the Safari Zone's), the Desktop option, the WoobPad option and Settings'
  `watchRow` on (the old ids kept: an installation's settings).
- **The WoobPad option** (`woobpad`, `env.padOption`, read live; the shell's `deps.padOn`): off, no row
  (the game's own POKéNAV / POKéGEAR row), `Sh.openWatch` refuses, no field banner (`Sh.frame` returns
  before `Nt.drawField`; notifications still come and the PC's desktop shows them; `X._test.post` posts one), the
  PokéNav takeover stands down (`src/pokenav.lua` `enabled`, `Pn.enabled`), Gen 2's `Gen2Pokegear` from
  START is the game's own (Fly / the walls' map still the `pokegear` option's), and Settings leaves out
  the WoobPad and PokéNav sections (`pad = true` on them). Tests swap `env.padOption` (pad_test, gb_test). `onSelect` runs with the START menu still on the
  Stack, so popping the pad's layer is the menu again.
- **The layer:** `woob_pad` (`Sh.PAD_ID`, also `Sh.WATCH_ID`), pushed `{ hideBelow = true,
  fullscreen = false }`: the START menu's box hides, the field is still drawn (the pad dims it).
  The desktop's stays full screen.
- **ctx:** `mode = "pad"` (`Apps.list` gives Boxes then; Oak, the Hall and Decorate want PC rows
  and drop out; apps with `pad = false`, Log Off, are left out), `warm` (no boot), `finish` /
  `done` / `logoff` put it away, `over(open, state)` as the desktop's (back with `ctx.resume`),
  `sheet(kind)` the pad's own.
- **The device:** `D.PAD_PAGE` (160 tall; the body over the hints), `D.padLayout` (a 6-unit bezel:
  the screen about 130 units tall), `D.screenLayout` (the menu bar, the grid, the dock, the windows:
  shared with the PC), `drawPadDevice` (the game dimmed, the aluminium edge, the glass, the camera,
  the top button = "power": put away). No boot, no shelf (`padTransfer` does nothing), the hints
  under the body. B on the home screen: `logoff()` at once. The W menu: About, Notifications, Put
  Away (the PC's: About, Notifications, Log Off).
- **Notifications:** the "notes" sheet (both devices) is the drawer, `src/notes.lua` (Nd, each
  desktop's own, `D.drawer`). A press in the screen's top 12 units dragged down more than 4 starts
  a pull (`Nd.pullBegin(screenH)`, `pullTo`, `pullEnd`: open past 20 units or a third of the way);
  `r.sheet` is "notes" from then on and the drawer takes the pointer (`Nd.pointer`, units) and the
  buttons (`Nd.input`) until it answers "close" or "open", rec (`notesDid`). `r.sheet` clears at once
  on closing; the drawer slides up by itself (`Nd.visible()`). Cards: `Nt.drawCard(..., glass)`,
  their places and swipes kept on the records (`uiX`, `uiY`, `uiFling`, `uiAt`, `uiAll`); one
  flung off is `Nt.remove`d, Clear flings them all a moment apart. The first D-pad press only rings
  the chosen card. The frost: `src/frost.lua` (Fr) catches the screen's drawing (`Fr.begin` before
  the wallpaper, `Fr.finish` after the zoom: back to the target before its `push("all")`, or the
  pop puts the catching canvas back) into a canvas the target's size and a sixth-size copy, and
  `Fr.draw` lays the copy through a 25-tap blur inside a rounded rect. Headless (no canvases or
  shaders): a darker tint instead.

## Notifications

- **Each app's switch:** `Nt.SETTING[app]` (`notifyAuction`, `notifyGts`, `notifyBank`,
  `notifyErrands`, `notifyChallenges`, `notifyNews`; on unless set false) is read in `Nt.push` through
  `deps.setting`: off, the push returns nil and nothing is kept (no banner, no list entry, no sound),
  whichever path it came by. `Nt.APPS` is Settings' order; main.lua hands both to the windows as
  `env.notifications`. Settings > Notifications (`src/apps/settings.lua`, section `notify`) makes its
  rows when it opens: Banners (`notifications`), then each app that's installed with its icon, R-Bay's `soonMinutes` under R-Bay. A switch list taller
  than the window scrolls (`st.toggleTop`: the cursor's row kept in view on a press, the wheel free).

`src/notify.lua` (Nt), made in `main.lua` and handed to the models as `deps.notify(kind, data,
quiet)`: `Au` ("outbid" in `refund`, quiet when the player's own `Au.bid` lost it; "soon" once per
bid at `deps.soon()` seconds before the end (Settings `soonMinutes`: 5 / 10 / 15 / 30, the
Settings app's choice row), `b.soon` kept in the record; "won" / "lost" in `Au.settle`) and `Gx` ("gts" in `Gx.settle`).
`main.lua`'s `notify` makes it quiet while the player is looking at that app's window.

- **Records:** `{ kind, app, title, text, sp, at, state }`, the text made once (`T.f`), 20 kept
  (memory only). `state` is handed to the app as `ctx.resume.state` when it's opened from one
  (R-Bay `{ tab, key }`, the GTS `{ tab = "deposit" }`).
- **Banners:** a queue of three (older than ten minutes: the list only), `Nt.step(clock, canShow)`
  shows them one at a time (`IN` / `HOLD` / `OUT`). With no host open, `Sh.frame` draws the
  field's (`Nt.drawField`, `K.place` on the game's own pixels, `Nt.FIELD`) only while `Sh.free(game)`
  (the engine's quicksave test: the field, not `Hud.busy()`, `Hud.startButtonAllowed()`); one showing
  when the field stops being free (a menu, a script's message) goes back to the queue's front unless it was
  already sliding out, and comes back whole without its sound again (`rec.sounded`); the full-screen host
  (`Tm`: the modern menus, the 3D map, the Pokémon Center) steps it as not free, so the banner waits there
  too (the desktop and WoobPad show their own); a press
  on it (`Nt.hitField`) opens the watch on that app. The desktop shows it under its menu bar, the
  watch over its screen (hits "notify" / "wbanner"). Settings' `notifications` off: list only.
- **The tick** moved to the shell: `main.lua`'s `tick()` once a second from `render.hud`, wherever
  the player is (the open host's session first): `Au.settle`, `Gx.settle`.

## The showcase

`tests/drivers/showcase.lua` is a driver to show WoobOS off by hand: a new game with made-up data and one
scene per feature. Page Down / Page Up step through them and Home makes the data up again from the first
scene. Run it with `POKEPORT_DRIVER_PACED=1` (real time). A new feature gets a line in its `all` table;
`WHEN` leaves out what a game hasn't got. `SHOWCASE_AUTO=<dir>` walks every scene through the same keys and
screenshots each. Settings changed by hand during it are the real ones.

## The Pokédex

- **The Size tab** (caught only, after Info; `st.tabs` "size"): the view's `sizeChart`. Heights: WoobleDex's
  measured ones first (`env.artHeight(sp, nat)`, both mains, from `exports.artHeights()` (its
  data/art_heights.lua) read once: by the engine's species slot on Gen 3, the sprite id on the Game Boy games,
  else the National Dex number): `standing` is drawn (the picture's drawn pixels that tall) and `width` is the
  room it takes and the scale's fit; a `long` one (its Pokédex number a length: Onix, Gyarados, Wailord) says
  "3.8 m · 8.8 m long" (`dex.size.long`). Without WoobleDex or a row, the page's `heightMeters` (Gen 3
  `dexEntry.height` / 10; Game Boy inches x 0.0254) and the picture's own proportions. The trainer: `src/size_art.lua`
  (`env.sizeArt`: `assets/brendan-height-sprite.png`, 40 x 70, its drawn pixels' box read from the file;
  1.7 m). A Pokémon's height is its picture's drawn pixels, not its frame: `env.dexSprite.measure(sp)` (both
  mains) reads the still picture back through a canvas once per species (`Sz.bounds`, `K.rescissor` after)
  and answers `{ fx0, fy0, fx1, fy1 }`, where those pixels sit in `draw()`'s size x size box round its centre;
  headless (no canvas) a stand-in box. The scale fits the taller one to the chart (x 1.1) or both across it,
  eased (`mv.sizeS`); gridlines at the first of `STEPS_M` giving at most five, feet ticks by `STEPS_FT`; both
  rise from the line (`mv.listAt`); labels kept apart when they stand close. `K.glassSwitch` takes a fifth
  segment (Moves / Where / Info / Size / Forms). Driver: scratchpad size_driver.lua (Emerald).

- **The model** (`src/dex.lua` Dx, `env.dex`): `Dx.open(s)` makes the book each time the dex opens: the
  regional list (FireRed / LeafGreen the first 151, Ruby / Sapphire / Emerald by `Dex.regionalNumber`) and
  the National one (1..`Dex.NATIONAL_MAX` through `Pokemon.speciesFromNational`: WoobleDex's to 1025) only
  when `PokedexData.isNationalUnlocked`; seen / caught by `Dex.isSeen` / `isCaught` (by species). A page
  (`Dx.page(entry)`, kept per species, made when one's chosen, never in a draw): `dexEntry` (category,
  height dm, weight hg), `_types`, `stats` (shown HP Atk Def SpA SpD Spe), `speciesMeta` (gender ratio:
  255 none, 254 all female, else (r + 1) / 256 female; egg groups, cycles x 256 steps, catch rate, exp,
  growth 0..5, `evHp`..`evSpe`, held items, friendship), the description (FireRed / LeafGreen
  `PokedexData.getEntry(sp)`, the others `Mapsec.readLua("pokemon/pokedex/entries.lua")[sp]`: both what
  WoobleDex wraps), abilities (`abilityName`, `SummaryData.abilityDescription`), learnsets (level, the 58
  machines by `canLearnTmIndex`, `eggMoves`, `MoveLearn.tutorMoves`), evolutions (a parent map over
  `_evolutions`, the chain from the first stage, `EVO_*` in words), Where (one pass over
  `Encounters.loadCacheFile`: land / water / rocks by the game's slot weights, fishing by rod, a map filed
  under two keys counted once, places through main.lua's `placeName`; WoobleSpawns below). The game's shouted words (BULBASAUR,
  POKéMON) in a sentence's case (`unshout`; HP PP TM HM kept). WoobleDex: `formsOf` + `formLabel`, `dynamax.gmaxMoveOf`.
  `Dx.reset` on `Pokemon.onReload`. `Dx.forms(entry, s)` (made when one's chosen: who's caught changes):
  the base, then each of WoobleDex's forms (a species of its own in the engine: its `slot`), seen / caught
  by `Dex.isSeen` / `isCaught` on that slot; `Dx.wooble` is the tests' seam. WoobleDex's `formsOf` answers
  only for its own species (#387+): the cart's (Meowth, Vulpix ...) come from `listForms` by `baseDex`
  (indexed once, `formIndex`, cleared by `Dx.reset`). `Dx.formEntry(base, f)`: an entry for a form (its
  `sp`, the base's number and name, `numText` "052  ·  Alolan" once seen, `baseEntry`), opened like any
  (`Dx.page` / `Dx.where`; a form without words of its own takes its base's description).
  The Game Boy games' model (`src/gb/dex.lua`) has the same `Dx.forms` / `Dx.formEntry`: there a form's record names
  its base (`Gd.formOf`: `baseSpecies`, `baseDex`, `form`; its own dex number is past 20000), its marks are in
  WoobleDex's save data (`formDex`; back in the game's tables during a battle), and no list has it. The Johto / Kanto
  lists stop at the cart's own 251 / 151: the engine adds a mod's species to the end of Gen 2's `newOrder`.
- **WoobleSpawns** (`modern_spawns`, the owner's; `src/spawn_area.lua` Sa, both dex models, every game): while
  its `isActive()`, a page's Where is made again each time it's asked (`whereNow`: its tables change with the
  seed, the mode and EVERY MAP's visits). `Sa.rows(id)`: its exports `locate(id)` (maps -> kinds), then each
  map's odds: since its 0.18.0 its `encounters(mapId, { period, time = "all" })` (`fromEncounters`: each
  section's chance / levels for the species, as its hook draws them; sections of the methods it replaces
  only, `cave` read as grass; Gen 2's times the best chance, every level; a map `locate` names with no
  section holding it `rare`); before that, worked out here (kept as the fallback for an older WoobleSpawns):
  `tableFor` (levels; a slot of its own its weight) and `poolFor` (COMPLETE: weight / the pool's size),
  per period with TIME OF DAY SPAWNS (one period only: `when`, "Grass · Night"); a map it lists with no slot
  holding the species is a legendary's home: `rare`. Gen 2 grass: MORN / DAY / NITE, pools 1-7 / 8-14 /
  15-21, the best of the three; its rods: rows of a running chance out of 255; Gen 1's Super Rod: a list.
  The cart's rows its own replace (`Sa.replaces`: grass, surf, good, super) drop; Gen 3's Old Rod and Rock
  Smash stay. Gen 3 needs its ids: main.lua `speciesId` (the `pokemon` content registry's `index`, read once,
  ~15 ms) and `mapGroupNum` (the `encounters` record). Seams: `Sa.spawns`, `Dx.spawnArea` / `speciesId` /
  `mapGroupNum`.
- **Tabs** (`st.tabs`, ids per Pokémon, `st.tab` the index, `st.tabId` kept across Pokémon): caught Moves /
  Where / Info, seen Where; "forms" after them while `#st.forms > 1` (the label is `dex.info.forms`).
  Not seen: `st.hint = { where = Dx.where(entry) }` when it's found somewhere (made in `choose`), the view's
  one Where card under the silhouette; `hasPage()` lets A / a tap open it.
  Forms: `st.base` (the grid's), `st.formAt` (the one shown, 1 the base), `st.formSel` (the Forms tab's
  cursor: Left / Right; A or a tap `A.FORM + i` opens it, `openForm`: `st.entry` the form's entry, its page,
  its tabs by the same rules; an unseen one only where it's found somewhere, its Where card with the forms
  under it). B from a form's page: the base's.
  `K.glassSwitch` takes a fourth segment after `size`.
- **The window** (`src/apps/pokedex.lua` state and input, `src/apps/pokedex_view.lua` drawing; main.lua
  hands the view in as the window's third argument): wide (>= 190 units) the grid left and the page
  right, each scrolling; narrow the two take turns. Unseen: a silhouette (the icon drawn dark,
  `env.monIcon(sp, x, y, size, frame, r, g, b, a)`) and "???"; seen: the card, the words, Where; caught:
  the radar (one kept 8-vertex fan mesh in the backdrop's colour; a page >= `WIDE_STATS` units wide puts
  six bars beside it, narrower the corners are labelled), abilities, the three tabs. Wrapped text is made
  when the text or the width changes (`st.lines`, by slot). No tables or strings in the draw: 0.000 KB a
  frame in-engine.
- **The motion** (pokedex_view.lua's `mv`, numbers only; `V.motion`): the view notices what changed since
  the last frame (`st.entry`, `st.mi`, `st.tab` / `st.kind`) and stamps `pageAt` / `gridAt` / `listAt`;
  everything else is eased toward the window's state with `approach(cur, target, dt, rate)` (frame-rate
  independent): the grid's top (`mv.top` follows `st.gridTop`), the highlight's row and column, the page's
  scroll (`mv.page` -> `st.detailTop`), the switches' thumbs, the moves' chip, the backdrop's colour
  (`mv.r/g/b`, also the radar's and the abilities' strips), the radar's values (`st.shown`), narrow's
  slide (`mv.push`). Settling in is `rise(e, dy)` (a `G.push` + translate) ... `settle(e, ...)` (a veil in
  the ground's colour fading out, then `G.pop`): always paired with the same `e`; hits are added
  untranslated (off by a few units for a third of a second). The picture's pop:
  `env.dexSprite.draw(..., scale, alpha)`, the feet kept where they stand. The fade is the kit's (`K.setFade` /
  `K.getFade`: `col` and `grad` multiply by it, reset each frame); direct `G.setColor` calls and
  `env.monIcon` take `K.getFade()` themselves.
- **The glass** (the kit's, shared with Condition: `K.glass(b, rad, a, tint, sheen, edge)`,
  `K.backdrop(b, clock, r, g, b, r2, g2, b2)`, `K.glassSwitch(x, y, w, h, shown, kind, a1, l1, a2, l2, a3,
  l3, size)`): `backdrop(body, clock)` (a pale wash of the type colour, four soft lights from one kept
  fan mesh drifting slowly: the first type, the second (or the first lighter), violet, pink) under
  everything, again under narrow's sliding page; `glass(b, rad, a)` = a faint shadow, white at `a`, a
  sheen (`SHEEN_TOP` -> clear, the top 16 units) and a white edge. Cells and the switches' tracks are
  lighter panes; the sprite box is the type colour at 0.74. Nothing behind a pane is sharp, so no blur
  pass is needed.
- **Every window's motion** uses the kit's helpers (numbers only, nothing made): `K.outCubic(t)`,
  `K.outBack(t)`, `K.inOut(t)`, `K.approach(cur, target, dt, rate)` (a value followed at the same speed
  whatever the frame rate), `K.rise(e, dy, dx)` / `K.settle(e)` (always paired with the same `e`: a push,
  a translate and the fade at `e`; `K.frame` resets the depth), `K.stagger(since, i, each, dur)` (no
  cutoff on `since`: a branch flipping inside a garbage measurement made LuaJIT compile a trace there).
  R-Bay and Slots draw their own dark backdrops (soft lights over a night colour) and dark panes through
  `K.glass(b, rad, a, tint, sheen, edge)` with a dark tint. `env.appIcon(app, x, y, size, a)` and
  `Wall.draw(..., fit, a)` take an alpha; the icons' glyphs take the kit's fade themselves.
- **The PC's and WoobPad's way in** (2026-12-11; src/desktop.lua, each desktop its own numbers). The PC from the
  field (`ctx.fade`, set by the shell's `openDesktop` unless it's back from an app's errand: `warm`): `D.FADE`
  `IN` 0.16 s of the field going to black -- the draw is only that black, nothing answers -- then
  `ctx.seeField(false)`, the boot's clock started there (`r.t0`), and the black lifting off the PC over `OUT`
  0.2 s. The field shows under the black because the layer isn't full screen while the shell's `deskSee` is
  set (`SEE_DESK`, `Layer.draw` paints nothing then); on the Game Boy games `H.opaque("woob_os", false)` also
  makes the game's PC menu's carrier under it see-through (it's a black state of its own). WoobPad taken out
  (`ctx.rise`, set by `Sh.openWatch`, not by its reopen after a game screen): `D.SLIDE` `IN` 0.28 s up from
  under the foot along `pastAndBack` (a back-out curve, `PAST` how far over), the whole draw moved by
  `K.transform` and the field's dim with it (`r.dimK`); put away (`logoff()` on the pad): `r.leaveAt`, the same
  curve backwards over `OUT` 0.22 s, nothing answering, and the draw calls `ctx.logoff()` once it's down. An
  app's own `ctx.done()` / `ctx.finish()` still closes at once. The PC logged off (`logoff()` off the pad:
  `r.outAt`) goes the same way backwards -- `LEAVE` 0.16 s of black coming over it, then `ctx.seeField(true)` and
  `LIFT` 0.2 s of the black lifting off the field, the draw only that black; then `ctx.logoff()`, so the game's
  script (and its SE_PC_OFF) hears once the field is back. The desktop's layer is always the one that can show
  the field now (`push(nil, nil, true)`: `SEE_DESK`), full screen while `deskSee` is off. A row handed to the
  game's script (`ctx.finish(row)`) still closes at once: the game's own screen follows it. Tests move their own clock, so the five that
  open the PC or the pad zero `FADE.IN` / `SLIDE.IN` / `SLIDE.OUT` at the top; desktop_test and pad_test check
  the two on their own. Drivers: scratchpad `padpc_driver.lua` (Gen 3), `gbpadpc_driver.lua` (Crystal), the
  numbers made 2 s so a picture catches each partway.
- **The START menu's screens' way in** (2026-12-11; src/townmap.lua, `Sh.openFull(..., { grow = true })`: the
  game's OPTIONS on every game, MODS, and since the same day the modern menus out of a battle (`grow = not
  battle` in src/menus.lua and src/gb/menus.lua's window: the Bag, the Pokémon menu, a summary -- so a script's
  party list or a move to forget in the field too), the Pokédex (`Sh.openDex`, the Game Boy host's) and the
  trainer card, which still plays its own card dropping away before the screen shrinks. In a battle they open
  at once: the close's wait would sit between the battle and its menu. -- No longer (the owner, later that day):
  in a battle too (`grow = true`; the engine draws the battle under a layer that isn't full screen, so it shows
  behind), and the field's screens: the Town Map / Fly map (`Sh.openTownMap` / `openMapScreen`: `leave(after)`
  shrinks before the game's callbacks run), the PokéNav's apps, the Radio, the Game Boy games' move choices, and
  the scenes (`Sh.openScene`'s `grow`: a catch's page and nickname, a mod's page; the scene layer's own
  `sceneSee` / `SEE_SCENE`). The shops (their veil) and the Pokémon Center (its own fade) are as they were, and
  a battle's menus on the Kanto Gear's screen (another host).
  An evolution's is the dream (`Sh.openScene(..., { dream = true })`, `Tm.DREAM`: IN 0.5 s, OUT 0.3 s -- the owner's half second): the
  scene fades in over what's there blurred, with its gamma lifted (`GAMMA` 0.55 as a power on the colours, `GAIN`)
  and `FROM` 1.16 of its size, sharpening and settling to its own colours as it shrinks to its place; out, the
  same backwards. (First a white bloom the scene came out of; the owner asked for the blur and the gamma in its
  place.) One shader, `DREAM_GLSL` -- 25 taps over a sixth-size copy of the window's canvas, then the power;
  written as src/frost.lua's so OpenGL ES takes it (checked with `LOVE_GRAPHICS_USE_OPENGLES=1`) -- laid twice:
  the canvas sharp, the blurred copy over it by how soft it still is. Without the shader it comes as any other
  screen. Two things the waits made necessary: a screen asked for while the last is still on its way out ends
  that one at once (`Tm.leaving()` / `Tm.finishOut()`, in `Sh.openFull` / `openScene` / the maps) -- and who
  asks "may I open a scene" asks `Sh.sceneFree()`, not `not Sh.sceneOpen()`, or a second evolution right after
  the first would be the game's own; and a scene moving over a menu of ours (an evolution from the Bag's Rare
  Candy) has that menu drawn under it standing still (`underScene`, `ctx.frozen`: src/apps/menus.lua steps
  nothing). Three rules the waits made necessary (each was a black screen or a dead field before it; AUDIT_TODO
  C1-C3): a close the GAME asks for is at once (src/gb/menus.lua's `shut`, `Mn.closeOurs`: `ctx.done()` then
  `finishOut()`), since its next step pops whatever is on top; a scene hands the game its answer only once it is
  off the stack (`ctx.done(after)` on the scene host: the evolution and catch windows pass `job.finish` as
  `after`), since a Game Boy battle pops blindly; and `Tm.close()` on a host that's on its way out runs what the
  shrink was waiting for (the layer taken away by a reset or a quick-load: the menu still answers the game, so its
  wrapped `isOpen()` goes false and the field gets its input back). A fourth (AUDIT_TODO H16): a scene asked for
  while the last is on its way out calls `Sh.sceneClear()` BEFORE making its job (src/scenes.lua's three openers,
  src/gb/scenes.lua's `free()`): the last one's answer clears the game's own state (EvolutionScene's `open` /
  `_onDone`, Naming's flag), which the new job has just set. Tests: gb_test's "with the transitions on" block,
  menus_test's reset and Bag blocks (B on the Bag and a battle's: the game told once, after the shrink),
  scenes_test's hand-over and map3d_test's Fly stand a canvas in so the transitions really run. Drivers: scratchpad
  `c12_driver.lua` (a battle's SHIFT and an evolution, Red via `mods_run.sh red <tag> c12_driver.lua woob_os`,
  and Crystal), `dream_driver.lua`, `battlebag_driver.lua`, `mapgrow_driver.lua`,
  `growall_driver.lua`; the old party / evobattle drivers have checks of their own that fail with or without
  this (written before the Bag was ours). `Tm.GROW` `IN` 0.2 s: the window fades in over the field as it grows from `FROM`
  (0.88) of its size about the screen's middle; `Tm.shrink(after)` the same backwards over `OUT` 0.16 s, the
  shell's close waiting for it (as a veil's does), nothing answering on the way out; B partway in turns it back
  from where it is. The whole window is drawn into a canvas the size of what the hud is drawn onto and that laid
  over the field with one alpha (premultiplied), a black coming up behind it that at 1 is the black the window
  stands on: one fade for everything in it, panes over panes and pictures alike, and no text made at in-between
  sizes (scaling the kit's transform would make a font per size). The canvas is let go as soon as it stands or
  is gone. The field shows under it through the same `see` as a veil (`seeField`, `H.opaque`; on the Game Boy games
  `H.opaque` turns the carrier of ours right under the layer see-through with it -- the trainer card's, a modern
  menu's, OPTIONS', a scene's -- and back to what it was after, so each carrier's draw paints black only while
  `self.isOpaque`). Where no canvas
  can be made (`Tm.canGrow()`, asked once: the headless tests) it opens and closes at once, so nothing there
  changed; optscreen_test stands one in. A mod's page opened on the scene host is as it was. Driver: scratchpad
  `grow_driver.lua` (the numbers made 2 s).
- **The hints' buttons** (2026-12-11): `K.hints` draws each hint's button as the player's own on what they're
  playing with. `src/hint_keys.lua` (Hk, `env.hintKeys`, handed to the kit by `K.setHintKeys(Hk.now)`):
  `Hk.now()` -> device (`"keys"` | `"pad"` | nil for touch), `N` (the same tables every call, filled twice a
  second: `N.key[id]` the key's words, `N.arrow[id]` when it's an arrow key; `N.kind[id]` face / shoulder / dpad /
  pill, `N.pad[id]` the words on it, `N.arm[id]`). The words are the Controls page's, one table: `Ct.padWords(pad,
  own)` -- the controller's own names (LB, RB, Start, Back: the owner's choice), a Nintendo pad's chosen face button
  by the letter printed on it -- so the page and the hint under it never disagree. The device is whatever pressed the button held now -- the
  engine's `Input.sources[btn]` keeps each press's source (`key:`, `pad:` / `joy:` / `hat:`, `touch:`) -- kept
  until another kind presses; before any: a controller if one is plugged in, touch on a phone, else the keyboard.
  The bindings are read as CONTROLS reads them (`Ct.raw(options, def)` over the engine's `BindingsMenu` button
  lists; L / R on the Game Boy games from the engine's defaults). In the kit a spec's label names its buttons
  (`MV.HINT_IDS`: A, B, L R, ^ v, < >, +, START, SELECT ...); `HN.key(label, x, y, ink, fill, draw)` measures and
  draws (one function for both, so `K.hintsWidth(list)` -- the desktop's fit -- can't drift from the draw): a
  keycap is a square with its side showing under it, a controller's buttons a circle, a cross with its arms lit, a
  flat bar, a pill -- never alike (the owner asked). A label that names no button, or a button the device has
  nothing for, keeps the plain cap. Nothing made per frame (key words memoised). Tests: optscreen_test. Driver:
  scratchpad `hints_driver.lua` (`Hk.set(device)`).
- **Haptics** (2026-12-12): `src/haptics.lua` (Hp, `env.haptics`; the option `haptics`, also Settings >
  Gameplay). The owner asked for light and few: a list's every step stays quiet. `env.haptic(kind)` from an action:
  `tick` (the party's next card, a Pocket, a summary's page or Pokémon, a box, a home page, the trainer card
  turned), `select` (an app opened, a Pokémon's menu, one picked up, a switch flipped), `land` (two trading places,
  one set in a box, an item across the pad, an icon dropped), `good`, `deny` (two short ones), `big` (an evolution, a
  jackpot). The sounds that already mean one (`SOUNDS`: `SE_FAILURE` -> deny, `SE_SHOP` -> good ...) come through
  `env.se`; `SE_SELECT` never does; a notification's own sound doesn't go that way, so nothing is felt in the field.
  A weaker one within `GAP` of another is left out; a `tick` within `TICK_GAP` of the last try too, so a held D-pad
  is felt once. The device is `Hk.now()`'s: `"pad"` every controller with motors (`setVibration`), else (touch, or a
  handheld's built-in controls with none) `love.system.vibrate` on Android / iOS, reached through the engine's
  compat shim; `"keys"` nothing. The strength is the game's own VIBRATION (`options.haptics`), off with it; a press
  of the engine's touch pad has buzzed already, so no `tick` / `select` on top. New windows: call `env.haptic` from
  the action, never a draw, and only for something big. Test: menus_test.
- **The banner's room** (2026-12-14): `Nt.drawField` centres it in the game's picture and the window, no wider than
  either less 8 units (a Game Boy's picture is 160 wide: `FIELD`'s numbers are the 240-wide one's). Its line
  (`lineFit`): one row down to `LINE1`, else two rows as big as fit, else two with the end cut; kept on the record
  until the room or the letters' width change. Test: gb_test. Driver: scratchpad `notefit_driver.lua`.
- **The menus' sounds** (2026-12-14): `src/sfx.lua` (Sx, `env.sfx`; the option `uiSounds`, also Settings >
  Gameplay). A screen asks for a part, never a file: `se("ui.move")` a cursor, `ui.option` a value stepped, `ui.page`
  a tab or page, `ui.click` something opened, `ui.confirm`, `ui.back`, `ui.toggle`, `ui.key` an on-screen keyboard's
  key, `ui.pick` / `ui.put` / `ui.swap`, `ui.deny`, `ui.success`, `ui.money`, `ui.appOpen` / `ui.appClose`,
  `ui.pcOn` / `ui.pcOff`, `ui.padOpen` / `ui.padClose`, `ui.notify` / `ui.outbid` / `ui.lost`. `Sx.play` answers
  nil once ours has sounded, else the game's sound to play: the part's stand-in, or the caller's own
  (`se("ui.deny", "SE_SELECT")`: what the game plays there), with the option off or where a file can't be had. It
  sits in `Sh.se` / `H.se`, so every `env.se` reaches it; `src/party.lua` and `src/bag_rules.lua` through `deps.ui`.
  A game's name (`SE_...`) goes straight through: the Casino's play, cries, items, evolutions, calls, the trainer
  card's flip on FireRed / LeafGreen / Emerald, the pad and its ball. A button held down runs one looped ticking
  (`scroll.ogg`) from the third step on (`QUICK`), ended by `Sx.step`. The volume is read at each play
  (`Audio._sfxVolume`, or `options.sfxVol` on the Game Boy games). The game's script plays its own PC off after our
  log off: `Sx.shut()` leaves that one out (Gen 3 `Audio.playSe` wrapped once, `__woobOsSfx`; the Game Boy host's
  `shutDown`). The files come from `tools/build_sfx.py` over the originals in `tools/sfx` (not in git): silence cut
  from both ends, one loudness; a new one goes in its table, `ROLES` and `assets/sfx/credits.txt`. Test: sfx_test.
- **Moving between screens** (2026-12-11): a screen opened over another comes in as a drawer from the right,
  frosted glass over the one under it (the owner asked for Apple's material in place of a vignette), its own
  backdrop easing in over the glass from a third of the way through and on past its landing: one move. (Glass
  all the way and then a pop of the backdrop, a touch bigger, read as two steps and harsher than no glass at
  all: the owner, 2026-12-11. Nothing is joined end to end, nothing changes size.) Backing out is the same
  backwards, the screen easing to glass over the first part of its way out (no wait before it moves: B must
  answer at once). A device without
  canvases or shaders has no glass: there the screen underneath darkens under a vignette and gives a little to
  the left. Retro is the same drawer, gliding as smoothly (stepped across in five it read as harsh and slow: the
  owner, 2026-12-11), dressed a Game Boy Advance's way: `K.vignette` is a dither
  over the screen underneath (one dot in four, a checkerboard once the drawer is 0.6 of the way over, none at all
  under its last quarter -- the glide eases, so a drawer backing out is all but gone long before its move ends, and
  a dither held until then popped off after it: two 2 x 2 pictures through one kept quad, half a unit a dot); `K.edgeShade` the panels' two-line edge and a hard shadow; `K.landFlash(b, p)` the
  frame's light flash as it lands (the beat the glass themes get from the pop); the screen underneath stays
  where it is. The kit's pieces, numbers and a few kept meshes and pictures only:
  - `K.pace(kind)` -> seconds, always 0.10 .. 0.30: each kind's own length (`push` 0.25, `back` 0.2, `swipe`
    0.14, `tab`, `sheet`, `pop` 0.15) times the next of seven factors (0.82 .. 1.1), so no two moves in a row
    last the same. The owner set the pace by feel (2026-12-11: quicker than the first try, then a screen in at
    about 0.4 s all told -- the glide and the pop -- and out in about 0.2). Ask it once when the move starts, never per frame.
  - `tr = K.newTurn()`, `K.turn(tr, dir, clock, kind)` (1: a screen over this one, -1: back out),
    `K.turning(tr, clock)` -> how far (0 .. 1 eased), how much of its own backdrop the moving screen shows
    (in: eased 0 .. 1 from 0.3 of the whole -- `tr.dur` and `tr.pop` after it -- to its end; out: 1 .. 0 over
    the first 0.6 of the way) | nil when still.
  - The glass: `K.glassCatch()` -> true when what's drawn until `K.glassCaught()` (the screen underneath) is
    kept, blurred (`src/frost.lua`, one of the kit's own handed in by main.lua: `K.setMoveFrost`; caught every
    frame of the move, as the notifications drawer does). `K.glassOver(k)` .. `K.glassOver(nil)`: the
    `K.backdrop` drawn between is that glass under a wash, with its own lights at `k` over it. So any window that draws its backdrop through the kit gets it with no change. Under
    glass the screen underneath stays where it is: the blur has to reach the drawer's far edge.
  - `K.slide(b, dx, dy)` .. `K.slideEnd()`: everything between drawn that far across (the origin moved by
    whole pixels) and clipped to `b`. `K.clip(b)` .. `K.unclip()` is the clip alone: while one is set,
    `K.scissor` can't get past it (a page's own `K.scissor(body)` stays inside the window while it slides), and
    they nest (a list's clip, a value's inside it). A window that sets `G.setScissor` itself escapes it.
  - `K.mute(true)` .. `K.mute(false)`: no hits taken (the screen underneath, the one leaving).
  - `K.vignette(b, k)` (an even dim and a ring of black towards the edges; flat in Retro and without meshes),
    `K.edgeShade(x, y, h, k)` (the drawer's shadow on what's under it).
  Without glass the page underneath is drawn `GIVE` (7%) of the width aside; the drawer always covers what that
  leaves bare.
  OPTIONS / MODS (`src/apps/options.lua`): `drawPage(p, body, clock, live)` draws one page, `W.draw` two while
  `st.turn` runs (`st.other`: the page under the new one, or the one that left); a page's description measure is
  kept on the page. A choice's words swipe (`st.swipe`: the old words out the way it was turned, clipped to the
  value's room), the row answered flashes (`st.flash`), the chosen row's ring glides (`p.ringY`, in the list's
  own space). The modern menus (`src/apps/menus.lua`): what's on screen is told apart by its state's table
  (`screenNow()` -> kind, state, how deep), a change starts the turn, and the screen it came from is drawn from
  the state kept in `st.fromObj` (the party's list under its own summary by lending `P.view`); a state that
  can't be drawn any more drops the move. Tests: optscreen_test (the turn, the swipe, the kit's pieces).
  Drivers: scratchpad `trans_driver.lua` (the window's clock held through `env.now`), `mtrans_driver.lua`
  (`K.pace` swapped for 2 s so a picture catches a move partway).
- **The text size** (Settings > Display, the mod option `textSize`: 100 / 115 / 130): `Settings.textSize(option)`
  picks whichever changed last (the app can't set the mod's option, so the option's value last seen is kept
  as `textSizeOpt`); main.lua's `applyTextSize` puts it on the kit at load, once a second and when the
  Settings app changes it. The kit draws every text at size x `K.textScale()`, grown round its line's
  middle; `K.width` / `K.fit` measure at it, so a fitted text still fits; a line given `align` + `w` that
  fitted at 100% shrinks back into `w`; `K.lineH(size)`. Windows add room that's zero at 100% where stacked
  lines or fixed rows need it (`(K.textScale() - 1) * size`): 100% stays pixel for pixel as it was.
  Checking it: the kit's audit (`K.audit = { n = 0 }`, then `K.auditIssues`: texts overlapping each other
  or out past their clip; `K.auditLayer()` starts an overlay, which K.dim / K.sheet / K.toast do), run at
  100% and at the size by `tests/drivers/textaudit.lua` around each shot: `SHOWCASE_TEXT=130` (with
  `SHOWCASE_AUTO`) and the probe's `PROBE_TEXT=130` log what's new as `TEXT` lines. It can't see text
  running into shapes: look at the shots.
- **Testing motion headless:** the windows' motion runs on the wall clock while headless frames outrun
  it, the tests' stand-in graphics allocate on each `push`, and LuaJIT compiles the new motion's traces in
  the first seconds (a one-off on the heap): garbage checks of a window draw for a while first (the Game
  Boy test 150 frames, the summary 1.2 s of wall clock). The Mart, Bank and News avoid `K.rise` (offsets
  and fades instead) for the Game Boy test's sake.
- **The picture** (main.lua `env.dexSprite`): Emerald's own front animation (`MonAnim.newSprite` +
  `summary` when one's chosen, stepped 60 a second in the draw, its frames' pictures kept by species and
  frame, drawn from `sprite.x2 / y2 / matrix` without the engine's per-draw `transform` tables); done, or
  on the other games, the still picture breathing from its feet with a hop when it's chosen.
  WoobleSpritePack (`g9-battle-sprites-gen3`, its `exports.isActive` / `hasSprite(national, "front")` read
  when one's chosen): its `frontPic` wrap answers one frame of its animated sheet per call (8 a second by a
  shared clock, a fresh `{ image }` table each time), so the chosen one's picture is asked again 16 times
  a second (`PACK_EVERY`) instead of kept; Emerald's MonAnim still moves it (the pack's `framePic` answers
  nil, so its frames fall back to that picture). `env.dexSprite.pack()` for the probe. The cry
  (`Audio.playCry`) on A or a tap of the picture.
- **The takeover** (`src/shell.lua` `wrapDex`, `Sh.openDex`): `show(dex, opts)` of `src.ui.game3.pokedex`
  and `src.ui.game3.rse.pokedex` (Ruby / Sapphire's is the same table), wrapped in `Sh.ready` (after
  WoobleDex's priority-1 re-runs) and re-wrapped when another mod has put its own `show` in since
  (`Dm.show ~= w.fn`). Ours opens full screen through `Sh.openFull(..., { mode = "dex", backKey =
  "dex.toMenu", classic })`: START closes it and calls the game's own (`ctx.classic`). Settings
  `pokedexApp` (Gameplay) off: the game's. The mod's option `pokedex` (options.lua, `env.dexOption`, read
  when asked) off: `dexOn` and `pokedexAvailable` false (no takeover, no app) and the Settings row
  hidden (`gameRows`, made when Settings opens). WoobleDex's Register Owned (its `show` wrap, which ours doesn't
  call) through its API 3 `registerOwned(session)`, before ours opens (START or the app). The catch
  screens (`showRegistration` / `showCaughtMon`) are drawn inside battle: the game's.
- **The app**: `pokedex`, glyph `dex`, available once `FLAG_SYS_POKEDEX_GET` (`Dx.available`, every game).
- **Tests**: `tests/pokedex_test.lua` (the cart's data: Poliwag, Bulbasaur, the gender ratios, Magikarp's
  rods; the rules; the window wide and upright; the takeover, START, the setting; the search).
- **The search** (`src/apps/pokedex.lua`): `st.kb` while the keyboard's up (`text`, the D-pad's key `cur`,
  `from` the selection before it, `hit`); the keys `KB` (`st.KB`: each key's row, left edge and width in
  tenths of a row; `A.KEY + k`), `A.SEARCH` (the magnifier, `searchButton` in `drawGrid`; the D-pad's Up from
  the top row is focus `"searchBtn"`), `A.KB_GO` (the match in the field), `A.KB_SCRIM` (outside: put away,
  the selection put back). `search(list, text)` (`st.search`): letters and digits only, lower case; digits:
  `e.num`, else the nearest; a name: only the seen, the first that starts so, else contains it, else the
  smallest edit distance (to the name's start or the whole name) within a third of the words' length. Each
  key typed chooses the hit (quiet), the grid follows. No physical keyboard: the engine's `love.textinput`
  isn't passed to mods, and the keys are the game's buttons. Drawn by `drawSearch` (the view) last, over both
  layouts.

## The 3D map

Clean room: the idea of a 3D region map (TERRARIUM's for Gen 1) and none of its code; nothing from
the voxel diorama mod in the engine's checkout either (another author's).

- **Built to scale** (`src/map3d/world.lua`, Wd; `deps.world` of the model). Every region a world of
  its own (`Wd.REGIONS`, `Wd.build({ region })`): Hoenn whole; FireRed / LeafGreen's Kanto and the Sevii
  Islands' three pictures, each the maps whose section is on that picture of the Town Map (`pictureOf`:
  the engine's `Position.regionFor`; `deps.pictureOf` / `deps.layouts` in the tests), each from a town of
  its own (`root`). With no maps (headless) the model falls back to the Town Map's region. One world unit
  is `Wd.MT` = 16 tiles.
  - **Placement** (`Wd.place`): the outdoor maps (`Dataset.isOutdoorMapType`, not `SKIP`: underwater,
    prototypes, Sky Pillar's top, Mt. Pyre's summit, Navel Rock and Birth Island) walked by their
    connections from the root with their true sizes; the groups no connection reaches go in by a door
    that meets a placed map (a warp's `destWarp` is 1-based), else through a gatehouse (in from one map,
    out to the other: the gate's own width between), else by a fit of the Town Map's cells to tiles over
    the placed maps (the biggest group left first; one scale for both axes when only a few maps fit it:
    an island's); after each placement the doors are tried again (the Safari Zone's areas once its middle
    is in, Berry Forest once Three Island is). Each settled where it covers the least open ground
    (`occupancy` / `occMark` / `clash` / `settle`). `INTO`: Sootopolis into Route 126's island, its outer
    rock cropped.
  - **Stand-ins**: a map `X_CONNECTION` stands in for `X` along the connections (Saffron City's: the
    city's middle without its gatehouses, an exact 48 x 40 cut of it). `X` isn't placed again; where it
    lies under the stand-in comes from their tiles (`standInOffset`); its doors inside the stand-in move
    onto it (`m.warps`; the gatehouses' are the routes' own), and `byId[X]` finds it, offset (the player
    in Saffron).
  - **Tiles** (`world.cls`, per tile, flat arrays filled in order first: plain arrays, light on the
    collector): `BEH` names a class outright (water kinds, grasses, sand, ash, soil, walkable mountain
    ground `MOUNT`, slopes `ROCKY`, bridges, logs); else the collision byte (41 water, 24 tall grass,
    113 a door, 160-163 ledges, 7 and 130 (a sign) a wall); a wall by its art (`readArt`: each tileset's `mids.idx` /
    `mids_over.idx` / `palettes.bin` through `Dataset.cache`, decoded with `NativePack`; per metatile the
    quarters' colours as seen from above and the shares of leafy, water and rock pixels): a tree, rock or
    something built. Doors: each warp to an unplaced map, its kind from where it leads (`KINDS`), its
    footprint the block of built tiles above it from the same half of the tilesets (FireRed / LeafGreen:
    a gatehouse entered going south, the block under it; a doorway two tiles tall, Stern's Shipyard,
    from two above), then up to two rows of the roof's top (top-layer art the player walks behind, not
    walls: `roofTop`, judged on the run's inner tiles, a dome's corners showing the grass) so a Center's
    or a Mart's four rows are all in it and its front is its two wall rows. A footprint runs along a row
    only halfway to another door three or more tiles off (`lo` / `hi`: Mauville's house built against
    its Mart); a door over half or more of another's footprint is the same building (`d.shares`: a
    museum's two doors), drawn once. The probe-style check: count the leftover `C.SMALL` blobs by map
    and the doors with no footprint (Sootopolis's doors in the crater rock have none, rightly).
  - **FireRed / LeafGreen's tiles**: their rough sea and the Cycling Road's water are sea (`BEH`); the
    open sea is all one sea tile (a Sevii map's own ring of rough water is drawn lighter than the sea
    past it and would show the map's rectangle); bridges are plain ground, so a strip of it at most three
    across with water on both sides, not grassy, is a bridge (a deck, `bkind` low).
  - **The gaps** between maps: each map's border (`L:midAt` past its edge) from the nearest mainland
    map, looked up through smooth noise (`WARP`) so the seams wind; the open sea's side only so far out,
    its reach noisy too.
  - **Cut-off land** (FireRed / LeafGreen; `world.grown`): where a map's edge cuts through land that
    faces the sea (the Sevii Islands' mountains and forests run on past where the game stops drawing),
    each run of it grows on out a third as far as it is long (at most `GROW`, 14) in a half ellipse, its
    outline wandering in noise; a forest by its edge rows repeated (its trees in step), rock as the map's
    commonest rock with rock all round it (a mountain's top, not a cliff's face). Only over the sea:
    never into another map, nor the forest or rock filled in between.
  - **Heights** (`heights`): a staircase read off the art's own steps, not a depth map of it.
    - **Levels:** the walkable areas (tiles joined the way the player walks, `STEP_WALK`; cut at
      ledges, cliffs, trees, walls and water; across two maps only where both are joined to the
      mainland). An area by the sea or the edge is the ground's level, 0.
    - **Steps:** going north across a band of cliff (up to `BAND` rows of rock, a waterfall or a slope)
      from one area to another, the other is higher: a step for every two rows of face, at most three.
      A ledge is one step, down the way it's jumped. Each pair goes the way most of its crossings say.
    - **Solving:** each area's level is the fewest steps up from the ground's (buckets, `STEP_CAP`), so a
      cliff read both ways can't lift anything twice.
    - **Everything else:** forests, walls and filled land take the lowest level that reaches them without
      crossing rock; rock is the top of the cliff it is (the highest area within two tiles), deeper in
      a blend between the nearest low ground and the highest area it climbs to, smoothed a little,
      whole levels (`H.LEVEL` each).
    - **The great mountains** (`mountain(sumL, cx, cy, r0, base, summit, low)`): Mt. Chimney's summit
      area two levels over everything else (96 tiles of base), Mt. Pyre's two thirds of it (44); Mt.
      Ember's (Sevii 1-3) where its door to the summit is, three levels over everything else (52), the
      rock past its foot kept low (`low`: its map's corners stood up as columns otherwise); a round base
      (its edge in smooth noise) climbing to the summit in whole levels. Inside it the mountain is the
      height: rock on it, the ground a level under it (paths, routes and the trees on them: they stand
      on the ground, not on pillars), a town (a town's or a city's map) flat at the lowest it is under it.
    - **Tiny areas** (under `MIN_AREA` tiles: a cave's door in a cliff, a tile between rocks) aren't
      levels: they take the ground round them.
    - **FireRed / LeafGreen**: towns are flat (a town's or a city's rock isn't a cliff: Saffron's stone
      walls); ledges are hops on flat land, not steps (Route 5's ledges stacked into a staircase); the
      mountains filled in between the maps rise a level every three to four tiles in from their foot, up
      to six (Mt. Moon's and Rock Tunnel's ranges); land grown past an edge comes down to the shore, a
      level for every tile and a third from the water, after the great mountains so none stands on
      the shore.
    - **Water:** a lake up in the hills just under the land round it (`ws`, the water's surface; the
      sea's 0); bridges and logs have a `deck` over the water.
  - **Built in the background**: `Mdl.prepare(id)` / `Mdl.step(budget, id)` (only that region's job: two regions
    may be building at once, the field's and the Map's) and `Rd.prepare(G,
    region, budget)` run coroutines that yield whenever the slice is used (`pace` / `rbreathe`); main.lua's
    `frame` (the shell's `render.hud`, every frame) looks once a second which region the player is in
    (`Mdl.regionHere`: FireRed / LeafGreen by the picture the map's section is on), starts that one 4 s
    after the player is free and steps it 4 ms a frame; each region built once (Kanto, then a Sevii
    picture when they sail there). Opened sooner, the Map shows a loading bar (scene.lua `st.loading`,
    `whenReady(id, after)`: the player's region before `begin`, any other on L / R) and steps the model
    and then the meshes 12 ms a frame (`LOAD_SLICE`), the bar half each (`Mdl.progress` from
    `Wd.build`'s `opts.progress` marks, `Rd.progress` from the job's stages); done, what waited for it
    runs the frame after. `Mdl.toScale()` false (headless, no maps): no bar, built there and then. The
    per-tile arrays are let go once the meshes exist (`world.release`). Emerald: about 0.8 s of work
    (model 0.44, meshes 0.39 on a desktop), no slice over ~30 ms; FireRed's Kanto about 6 s of slices;
    a Sevii picture a fifth of a second all told. Each build keeps its own state across a yield: `breathe`
    puts back its `pace` / `cur` / `logf`, and render.lua's job swaps in its region's own `rkeep` (`keepOf`).
    A region whose build throws falls back to the Town Map's; both throwing, `Mdl.region` returns nil and
    remembers it (`Mdl.failed(id)`, cleared by `forget`): never built again every frame (main.lua's `frame`
    also asks under `pcall`). `world.release()` lets go the walkable areas, levels, grown land and the tiles'
    art too (the Game Boy worlds' as well, maps and doors kept).
  - **Kept on disk** (`src/map3d/cache.lua` Mc, `mod.cache`, `map3d/<game>-<region>/`): `world.lua` (the
    index, written last, deleted first: a half-written folder is never read), `terrain.bin` (the coarse
    terrain, seven bytes a sample, pure Lua), `meshes.bin` (every mesh's vertices and vertex map end to
    end as the GPU takes them: `FORMAT_W` 40 bytes a vertex, `FORMAT` 32, uint32 maps from 0; packed with
    `love.data.pack` 128 vertices a call, lz4), `picture.bin` / `atlas.bin` / `index.bin` (raw RGBA, lz4).
    Its stamp: `Mc.FORMAT` (4: the outline keeps the `standIn` aliases -- Saffron's `_CONNECTION` -- so a region
    read back finds Saffron as one built does), WoobOS's version, the engine's (`src.core.Version`) and
    `Wd.fingerprint` (every outdoor map's name, size, section, tileset, connections, warps and tiles hashed, ~20 ms,
    yielding every four maps; each layout read as `layoutNow` reads it -- the engine's while it holds it, else the
    cart's blob decoded and let go -- never `def.midLayout`, which would keep every outdoor layout for the session). The model reads the outline back (`readWorld`: maps, byId, doors, the box)
    and makes the places as from a build; the render job, `region.cache.kept`, makes the meshes from the
    bytes (`setVertices` / `setVertexMap` on `DataView`s) and the images (`newImageData(w, h, "rgba8")`);
    unreadable: `Mc.forget`, built afresh next launch. A build that isn't kept gathers its meshes' bytes as
    it makes them (`rkeep`) and writes them at the end. Hoenn: about 8 MB; read back in about 0.25 s, no
    frame over ~50 ms. The stamp only changes with the version: while working on the builder, delete
    `gen1recomp/mod_cache/woob_os/map3d` (a run leaves it; it's the installation's).
  - **Drawing** (render.lua's world path): the tiles' colours as one picture (2 x 2 texels a tile), a
    second vertex format with texture coordinates (`FORMAT_W`, built from flat arrays: `newMeshW`;
    flags 10 the ground, 11 a forest's top, 12 a building's front); chunks of 64 x 64 tiles: tops merged, walls where a tile stands over its neighbour, forests a
    canopy (flag 11: crowns in the shader) rounded tree by tree on their edges with a skirt, decks with
    rails and posts; the water a mesh of its own over water tiles only, at each one's level; buildings
    blocks with their roof's rows on top and their front wall's rows up their face (`KIND_H`); the
    landmarks `Tw.landmarks` (towns.lua's pieces at the doors and maps they belong to; `Tw.replaces`;
    one per building and one ship per harbour: the S.S. Anne has three doors). Kanto's: the Pokémon
    Tower and the Trainer Tower take their buildings' place (`SCALE_CAP` keeps them from towering with
    a wide lot), Silph Co. is a tall block of its own art (`KIND_H`, with the Pokémon Mansion and the
    Power Plant), Celadon's Department Store, the League on Indigo Plateau; Mt. Ember's crater on its
    summit (`W.ember`), as Mt. Chimney's.
    The near plane moves out with the camera (`NEAR_K`): a far view keeps its depth sharp.
  - **No flashing** (two faces on one plane, or a pattern finer than a pixel): a forest edge's skirt
    stops at its own ground (the ground's wall is below it); a deck's side stands only above the land
    beside it; a building block sits a hair (`E`) in from its tiles' edges, its walls from the lowest
    ground under it; the world's water waves a third as high (`WAVE`, the wave's height in the
    normal's y) so it never crosses a deck's underside or Pacifidlog's logs; the ground's picture has
    mipmaps; the forests' crowns fade out with distance, and where the tiles' art shows.
  - **The tiles' own art, full size** (render.lua `groundArt`, the shaders' `ART_GLSL`): every
    (tileset, metatile) the world uses once in an atlas, 16 x 16 a cell, 128 cells a row, half- and
    quarter-size copies (each pixel the mean under it) below at `lv`; an index image of one texel a
    tile (its cell's number from 1, red + green x 256; 0 none: the picture). The pixels come from
    `world.tile(pi, mid, out)` (the top layer over the bottom, both see-through the tile's mean; the
    tileset's `mids.idx` / `mids_over.idx` read again, `readPixels`, let go with `world.release`).
    `tileArt(tc, pic, r, w)` picks by `r`, screen pixels an art pixel (3D: `uArtK` / the fragment's
    distance from the eye; flat: `uArtR`, the picture's scale / 8): >= 1 the 16s sharp (sampled at
    texel centres, the atlas linear), the 8s and 4s between (clamped inside their cell), the picture
    under 1/8, so nothing shimmers. On what faces up, flag 11 and flag 12 (a building's front: its
    wall rows up the face); walls and sides keep the picture (the art would streak down them). Emerald:
    5743 tiles, an atlas 2048 x 1260, built in the job's slices; no textures with mipmaps are sampled
    after a branch. The flat map draws its picture through `FLAT_ART` (`R.drawPicture`).
    OpenGL ES (Android): its pixel stage defaults to mediump. What needs more is marked `WHP` (the
    `HIGHP` block: highp where the device has it, nothing on the desktop): the art's tile numbers and
    places, and the picture's texture coordinate, which comes in a varying of our own (`vTC`: LÖVE's
    `tc` arrives mediump). Never a global `precision highp float;`: LÖVE declares `effect()` before our
    code at the default, and our definition must match it (0.10.2 failed so: "overloaded functions
    must have the same parameter precision qualifiers"). No uniform is declared in both stages
    (0.10.1's `uEye`; the distance comes in `vRel`). Test with `LOVE_GRAPHICS_USE_OPENGLES=1` in the
    environment: the desktop then compiles as OpenGL ES with its rules, as a phone does. A shader that won't compile is tried again without the art (`shaderSource(false)`,
    `ART_NONE`): the map in 3D all the same, never the flat fallback for that. Whatever went wrong
    (the shader's compile log, a job's error, why a kept drawing couldn't be read) is `R.problem()`,
    shown on the map 12 s (scene.lua `drawProblem`, words `map.problem`): a device's failure read off a
    screenshot. A kept drawing that can't be read sets `region.keptFailed`; the scene has the model
    `forget` the region and builds it again behind the bar.
  - **The scene and the model**: places are the Town Map's sections, each one's cells the rectangles of
    its maps (`{ x, z, w, h }`), a door's small square for a section with no map of its own, and a place
    for a section the grid doesn't draw; the player's position exact in any of them (`inWorld`: the
    map's placement and the session's x, y; indoors the escape warp; the region built first if it
    isn't); each weather over its own map's rectangle. The zoom ladder comes in nearer for the world's
    size.
  - **Tests**: `tests/world3d_test.lua` builds a little Hoenn, and a little Kanto and Sevii island, of its
    own (fake layouts, the engine's connections and behaviours, `deps.art`, `deps.pictureOf`); the
    engine's own maps need the engine: the in-engine probe and the drivers cover them.

- **The storms** (Emerald): `Mdl.storm` reads `VAR_ABNORMAL_WEATHER_LOCATION` (1..8 Groudon's routes,
  9..16 Kyogre's, one rumour at a time; only the Weather Institute's scientist sets it, special 491),
  `VAR_SHOULD_END_ABNORMAL_WEATHER` and `FLAG_DEFEATED_*`, and names the route through the Town Map's
  `terraOrMarineCaveMapSecIds`. `render.lua` keeps two meshes per kind built around the origin (flags 5
  rain, 6 puffs, 7 grains; `uStorm` places and animates them, `uStormAt` / `uStormTint` shade the ground
  under them; separate uniforms per shader stage, for GLES's differing precisions). `scene.lua` reads it
  once a second, drifts it from `env.map3d.lastStorm`, draws the lightning and the flat map's version.
- **The everyday weather** (Ruby / Sapphire / Emerald): `Mdl.weatherSpots` reads, once per region,
  every outdoor map's (`Dataset.isOutdoorMapType`) own `weather` (Mt. Chimney's ash, Mt. Pyre summit's
  fog, Petalburg Woods' shade) and its coordinate events from `Space.bundle.events`: a weather event's
  trigger (`coord_weather.BY_TRIGGER`), or a script trigger's first `setweather` (Route 111's desert is
  scripts, not weather events). A route's weather spans its triggers' box on the map (`WX_PAD` past
  it), mapped onto the place's box; one cell across, all of it. A section that isn't on the grid comes
  in through the region map's `specialPlaces` (Petalburg Woods -> Route 104, Mt. Pyre -> Route 122).
  `Mdl.weather` resolves Route 119's and 123's cycles with the engine's `Weather.translate` (the
  session's `weatherCycleStage`) and gives each its ground (`y` highest, `y0` mean). The maps come from
  main.lua's `deps.maps` (the live game's `data.maps`); `Mdl.weatherData` is the seam the tests stand
  in for. `render.lua`: flags 8 (bits: rain, flakes, blown sand) and 9 (cloud lobes, clustered, flat
  based), one mesh each per kind (`WX_LOOK`: deliberately quieter than the storms), placed by
  `uWxArea` / `uWxMove` / `uWxLook` per draw with a draw range for its size; the ground's tint
  through `uWxBox[12]` / `uWxTint[12]`; a thunderstorm only flashes its clouds (no bolts). `scene.lua`
  reads it once a second (`st.wx`, eased in and out; `st.wxBy` for the card), and the flat map draws
  a tinted patch with a few marks. No Hoenn map uses snow, though the kind is there.
- **No two faces at one height** (`towns.lua`): two overlapping faces level with each other fight in
  the depth buffer and flicker. Walls under a hip roof stop `UNDER_ROOF` (0.01) short of its eaves (the
  overhang hides it); the Gym's walls stop at its badge band, and the band's top is the Gym's roof.
  Pieces stacked on a flat roof only cross it (their walls run down into the box), never lie on it.

- **The model** (`src/map3d/model.lua`, made in `main.lua` with `pixels(img, x, y, w, h)`, a
  canvas read-back): one Town Map cell (8 px) a world unit, x right, z down the picture, y up.
  FireRed / LeafGreen: `region_map_extract`'s `LAYOUTS[0..3]` (22 x 15 per picture, `map` and
  `dungeon` layers; cell (x, y) covers pixels (8x + 32, 8y + 32)), the pictures through
  `region_map_gpu.image("kanto_map" ...)`. Ruby / Sapphire / Emerald: `rse.region_map`'s
  `manifest().layout` (28 x 15; column c, row r = the cursor (c, r + 1) = pixels (8c, 8(r + 1))),
  the picture through `rse.scene_kit`'s `Kit.image`. The picture is sampled every 2 px (`classify`:
  the sea, a sea lane, the greens' lightness as height, a route's yellow, a faded route's beige;
  markers filled from around them), smoothed, mountains raised on our own `PEAKS`, towns levelled.
  The places are the grid's sections (town / route / landmark; a landmark in a town's own cells is
  on its card). Center / Mart / Gym come from the engine's map catalog
  (`MapCatalog.isKnown`: `<Town>_PokemonCenter_1F`, `_Mart` / `_DepartmentStore_1F`, `_Gym` / `_Gym_1F`), the badge from
  `Flags.forVersion(...).BADGES`' `gym`. Built once per game and region (headless: no picture, land
  under the grid). `live` reads visited / Fly (FireRed's `RegionMap.mapsecType` asked as the Fly
  map; Ruby's `mapSecType`) and the badges; `player` is the game's own position code
  (`Position.playerCell`, `rse.region_map.newState`), shown only on one of the map's places.
- **The drawing** (`src/map3d/render.lua`): meshes of our own (`FORMAT`: position, normal, colour
  and a flag: 1 the sea, waved in the shader; 2 a window, lit at night; 3 a cloud, its anchor in the
  normal, drifting, faded near the eye; 4 unlit) into a canvas `{ c, depth = true }` (msaa 4 when it
  can), drawn into the window's rect. The view-projection is kept in a table (sent `"column"`). `VPF` is the
  one a canvas takes: turned upside down in LÖVE 11, whose canvases have their rows the other way, and as it
  is in LÖVE 12 (the iPhone app's), by `love.getVersion`; the DS lands (`native.draw`) are given the same.
  `project` places the overlays with the same maths. Night
  and dusk come from the device's clock (`env.map3d.clock`, once a second). With no shader or mesh
  (headless), the land is drawn as flat polygons through the same camera.
- **The towns** (`src/map3d/towns.lua`, `Tw.build(region)` -> vertices for one mesh): the
  model's `tier` (0 a route's Pokémon Center, 1 a town, 2 an island's, 3 a city) sets the number of
  buildings (a city's blocks with window rows among them) and the ground (`Tw.ground`; Pacifidlog's
  `water` boardwalks); `ROOF` by section name; `STYLE` (a town's own structure, in its middle) and
  `LANDMARK` (a landmark section's: in its town when `within`, else at its cell) name `BUILD.*`
  pieces made of boxes, hip roofs, frustums and domes (`FOOT`: what they keep clear). Silph Co.
  and the S.S. Anne have no Town Map cell: they're Saffron's and Vermilion's own. Water-side pieces
  (a lighthouse, a pier, a boat, the S.S. Anne) find the nearest open water (`seaNear`).
- **The glass:** after each 3D frame a quarter-size copy (`blurTarget`, linear) is kept;
  `R.frost(G, x, y, w, h, rad)` draws it through the glass shader (25 taps, a rounded rect's signed
  distance) under an overlay; the scene's `glass(b, rad, a, tint)` adds a dark tint, a gloss and a
  rim (`win.glass`, also the Town Map's hint capsule). No 3D frame (headless): the tint alone,
  darker.
- **The zooms:** A steps through `ZOOMS` (4): the whole region, 0.55 and 0.3 of its size, then the
  close-up, a fixed `CLOSE_DIST` (2.4 units: a town is one cell) at `CLOSE_PITCH`. At the close-up
  `follow()` aims that much nearer the camera (along its yaw, so it turns with it) that the place
  sits in the middle of the view above its card: `st.cardLift` is the card's share of half the view
  (set as the card draws, the last frame's), solved through `Rd.FOV` for the goal's pitch and
  distance. A tap on the chosen place steps in (to near, the close-up, then back to 0.55). The
  wheel and two fingers stop at `MIN_DIST` (1.4: the tiles' art up close).
- **The cursor and the flat map:** the scene keeps a world cursor (`st.cx`, `st.cz`); the held
  D-pad (`dirX` / `dirY`, read with `isDown`) moves it in screen directions from the camera's yaw
  (north up when flat), slower over a town; let go, it glides (`GLIDE`) onto the nearest nav place
  within `SNAP`; `placeAt` (town over landmark over route) is the card's place (`st.here`). The
  right stick: the engine's `input.rightStickAxis`. Flat (`st.flat`, SELECT / the chip): `R.flatCamera`
  (an orthographic view-projection, heights lifting a little) and `R.drawPicture` (the world's
  picture with its tiles' art near, `FLAT_ART`; without a world the model's `region.picture`, its
  240 x 160 at world 0, 0; `R.drawLand` without either); L / R change the region.
- **The window** (`src/map3d/scene.lua`): the window contract plus `pointer(phase, x, y, id)` (the
  desktop and the watch pass a second finger's events, by its id, while a window holds the first:
  the pinch). Modes "app" (Fly: `env.map3d.fly`; `flyCheck`: the badge, a Pokémon that knows Fly,
  outdoors), "fly" (`opts.pick`) and "town" (`opts.classic`).
- **The takeover** (`src/shell.lua` `wrapMap`, `Sh.openTownMap`): `show` of
  `src.ui.game3.region_map` (FireRed / LeafGreen) and of `src.ui.game3.rse.region_map`, wrapped once
  per process (`__woobOs`), each for its own family. The layer is `woob_map` (`{ hideBelow = true,
  fullscreen = true }`), the host `src/townmap.lua`. Fly is handed back as the game's own map hands
  it: FireRed `onPick(symbol, number)` alone (as its `finishFly`); Ruby `onPick(id, {
  posWithinMapSec = 0, mapSecType })`, then `onClose(true)`. B: FireRed `onClose(nil)` (and
  `PartyMenu.returnFromFlyMap()` from the Fly map), Ruby `onClose(false)`. START: `orig(opts)`.
  Settings' `map3d` off (or the Desktop option off): `orig` at once. FireRed's `RegionMap.open` is
  never set (`hud.lua` would route input to it).

### The slab's edge

`slabMesh`: on the world built to scale its sides run to the world's own edge (`region.w / (cols - 1)` a
sample: the terrain's last sample fell short by up to a step on the south and east, and the world's rim
walls, the sea bed's blue, stood in front of the soil); each layer a little out from the one behind it
(`SLAB_OUT` 0.02 the soil, `SLAB_FOOT_OUT` 0.035 the stone, with a ledge on top): on one plane they fought
over each pixel. Not kept on disk (made with each load).

### At night: lights, the aurora, shooting stars; Hoenn's meteor

- **Lights** (`render.lua` `worldGlows`, made with the buildings while the world's tile arrays are still
  there, kept on disk as the `glows` slot, FORMAT `V`; `cache.lua` FORMAT 2, then 3 for the rocket's
  spotlights, so older kept maps are built again): flag `F_GLOW` 13 (13.5 pulsing). A vertex's position is its corner (x, y) and size (z), its normal
  the light's place; the vertex shader turns the square to the eye and pulls it a size towards it (the
  ground under it doesn't cut it), the corner passed on in `vGround`; the pixel stage a core in a halo,
  `* uNight` (the pulse in `vFade`: `uTime` stays in the vertex stage). Drawn after the weather with
  `setBlendMode("add")`, depth tested, not written. Sources: each footprint's windows (every other front
  tile beside the door, up to four) and a door lamp (`DOOR_LAMP`: a Center's red, a Mart's blue) with a pool
  on the ground; street lamps on a 5-tile grid of open ground (`cls` 10 with open ground round it) in maps
  named TOWN / CITY / ISLAND; the landmarks' own through `Tw.landmarks(region, lights)` (a crater's glow and
  the sky over it, a harbour ship's portholes, cabins and mast, the Space Center rocket's three spotlights:
  a lamp on the pad's front, a beam of 28 glows widening and fading up to a lit patch on the rocket). The
  kept outline's doors have no `foot`.
- **The sky** (`drawSky(..., skyOpts)`, 2D behind the map): `R.auroraNow()` (stubbable) 0..1, ten-minute
  spells of `os.time` (35% have one, easing in and out over their first and last eighth), three curtains
  of a kept 194-vertex strip mesh (rays from two sines along it), each drawn twice: rising from its
  brightest line and its foot fading in below it (no hard edge), added on; a shooting star in some 7 s
  spells of `t` (`drawShootingStar`: eight fading segments). The meteor (`drawMeteor(G, night, t, head, tail's
  end, r)`, a kept 4-vertex fan for the tail drawn twice, glow rings, the rock lit on its leading side; added
  on at night, laid over by day) is drawn after the clouds, over everything: its head `METEOR_AT` world units
  up `METEOR_FROM` (high, east and north) from the Sky Pillar's top, its tail `METEOR_TAIL` further, both
  through `R.project`, the rock's size by its depth; without the tower (`meteor == true`) high on the right
  of the sky.
- **The meteor's rule** (`model.lua` `M.meteor(region, s)`, Hoenn on Ruby / Sapphire / Emerald):
  `FLAG_SYS_GAME_CLEAR` and not Emerald's `FLAG_DEFEATED_RAYQUAZA` (Sky Pillar's top shows Rayquaza while it's
  clear: `SkyPillar_Top_EventScript_TryShowRayquaza`) / Ruby and Sapphire's `FLAG_HIDE_RAYQUAZA` (set after its
  battle, caught or beaten) -> the Sky Pillar's top `{ x, y, z }` (its `SKY_PILLAR_1F` door in the kept
  outline's doors, as towns.lua stands the tower; `region.pillarTop`) or true. The scene reads it with the
  storm (`st.sky.meteor`) and passes `st.sky` to `R.draw`. Tests: `tests/world_test.lua` (the flags), the scratchpad's `night_driver.lua` (shots, the
  aurora forced).

### The spot's menu, markers and the snap

- **The menu** (`scene.lua` `openMenu` / `fillRows` / `takeRow` / `drawMenu`): A at the cursor
  (`st.nearMark`: the marker drawn nearest the cursor last frame, checked it's still there), a tap on the
  land (`A_GROUND` 1006, a hit over the whole body under every other one; `groundAt` through
  `R.unproject(sx, sy, y)`, the projection solved for x and z at a height, then twice on `Mdl.heightAt`;
  flat: height 0), a second tap on a place's pin, a tap on a marker (`A_MARK + i`). Rows: `fly` (a town with
  `canFly` while Fly's allowed: `mode == "fly"`, or the app with `st.flyMon`), `waypoint` / `clear`
  (`env.gps` and a region built to scale), `mark` / `unmark`, `zoom` (the Town Map, whose START is the
  classic map). Hits `A_MENU + i`, the picker's `A_PICK + k`; anything else tapped closes it. While it's
  open the input is the menu's (`menuInput`); `W.hints` HINTS.menu. START zooms (`setZoom`), A no longer.
- **Markers** (`src/marks.lua` Mk; `env.marks` on both families): `mod.save` "marks" `{ list }`, read back
  on `save.loaded` / `checkpoint.restored`; `Mk.MAX` 20; one per place (`m.place` = the place's id, placing
  again changes its kind). Drawn after the line (`drawMarks`) in 2D through `R.project`: a stem to the
  ground, the badge `max(3.4, min(7, 85 / depth))` units over it (so it faces the screen at every angle and
  never shrinks away), an added halo by `R.night`; `drawBadge` (the flag, a five-point star as triangles
  round a pentagon, the berry, a Poké Ball) is `W.drawBadge`.
- **The snap**: `SNAP` 0.6 units (was 1.1), `GLIDE` 5 a second (was 11), the cursor `CATCH` 0.8 as fast over
  a town or landmark (was 0.55).

## The GPS

FireRed / LeafGreen / Ruby / Sapphire / Emerald (`env.gps`, main.lua) and Gold / Silver / Crystal (src/gb/main.lua),
HeartGold / SoulSilver (`src/gen4/gps.lua`;
Red / Blue / Yellow have none: no waypoint row).

- **The walk graph** (`src/gps/graph.lua` Gw) over a reader per generation (`deps.reader`; its interface in
  graph.lua's header): `src/gps/read3.lua` (Gen 3) and `src/gps/read2.lua` (Gen 2; below). Every map but
  those never walked through (the reader's `SKIP`) and houses with one way in and out (one warp destination,
  no connection). A map's tiles (`Gw.tiles` -> the reader's `build`, the last `KEEP_TILES` kept), Gen 3's:
  `src.core.CollPermissions` (the engine's own; `src.world.gen2.*` is refused a Gen 3 mod) for land and
  ledges (their hops in `LEDGE_HOPS`), `Collision.isWaterOn` minus waterfalls for water, the behaviours'
  one-way walls, elevations; a warp's tile fires as `collision.lua`'s `installWarps` decides; Cut trees, Rock
  Smash rocks and Strength boulders (`def.objects`, `FieldMoves.GFX_IDS`) are `rec.obst` bits (the reader's
  `HMS`: `{ bit, key, word }`; Gen 3 `CUT` 1, `ROCK_SMASH` 2, `STRENGTH` 4, `GO_GOGGLES` 8 -- Route 111's desert
  edges: coordinate events whose scripts `checkitem` the Go-Goggles, through their jumps; main.lua's `can` answers
  an entry with `item` from the Bag): walls unless the walk's `hms`
  has that bit, `OBSTACLE` steps more when it does, the bits a way used kept per state (`MK`,
  `reach(i, d, hm)`; masks with LuaJIT's `bit`, the sandbox's copy). The walk (`Gw.walk`) is the player's: a
  state per tile and elevation (17: 0..15, 16 surfing), a bucket queue (a ledge's hop is 2), a firing warp
  ends it. Points: an arrival
  on every warp's tile and each connection's landing, an exit on each firing warp and each run (`RUN` 12) of
  an edge's tiles; ways: each arrival to each exit of its map it walks to (on foot `EL`, with Surf `ES`, -1
  none; through the obstacles `EHL` / `EHS`, the bits that took `EML` / `EMS`: FORMAT 3), an exit to where it
  leads (the reader's `destOf`; Gen 3 through `Collision.resolveWarpDestination`, dynamic ones left out), the
  reader's `links` (rides a script makes: Mt. Chimney's cable car; Gen 2's S.S. Aqua, gated: a link's `gate`
  bit makes its ways `EHL` / `EHS` only). Built in the background (main.lua `frame`, once the 3D
  map's region is ready, 3 ms a frame; 0.4-0.8 s in all), kept on disk as `mod.cache` `gps/<game>.txt`
  (lines M / N / E and a closing `END <maps> <nodes> <edges>`; stamped by `fingerprint`: FORMAT, versions, and on Gen
  3 `g3c|maps:warps:conns:bytes|hash` over warps, connections, the HM objects, coordinate events' places and
  scripts and every layout's bytes). A file cut short or damaged is dropped and built again; a build with a map
  that couldn't be read isn't written; a build that fails is tried again after `RETRY` (60 s). Each map's tiles
  are read once (`packRec` / `unpackRec` keep them packed for the ways pass). `Rt.spotAt` turns a hit on a
  stand-in map (`*_CONNECTION`) into the real map. Not edges on Gen
  3: boats and ferries, Emerald's cracked floors (`setholewarp`), Dive.
- **Gen 2's reader** (`src/gps/read2.lua`; the engine's `src.world.gen2.Permissions` / `FieldMoves` / `Map`
  and `src.core.CollPermissions`, all open to a Gen 2 mod): every map and tileset are already tables
  (`gen2Maps`, `gen2Tilesets`), read straight, nothing loaded. A 16 px square's collision from its block
  (the block's FIRST value: the World edits `def.blocks` in place for Cut, Whirlpool and scripts and keeps
  the old ones in `world.blockEdits`, `deps.edits`); land / water by `CollPermissions`; ledges are hopped
  from their OWN square two squares on when the step is refused (`rec.hop`, `Permissions.ledgeFacings`;
  graph.lua's `move`), one-way walls (`rec.block`: `Permissions.stepPermitted`'s refusals, worked out only
  near a side wall), ice slides on (`rec.ice`, `slide`), a warp fires where a warp event sits on a warp
  collision (doors, stairs, caves, ladders, pits, carpets). Obstacles: Cut trees (a tile here: land once
  `FieldMoves.CUT_BLOCKS` swaps its block), rocks and boulders (objects, movement 0x18 / 0x19), whirlpools,
  waterfalls (`rec.upOnly`: an obstacle only climbing; down, the water carries the player); the story's
  gates, found in the cart's own maps by `scan` (flags differ by cart): Sudowoodo (movement 0x17), the big
  Snorlax (its 2x2), Mahogany's man on the square its scene stops a player at, Victory Road Gate's black
  belts (two) and its Badge check's squares, the Cycling Road gates' squares (a Bicycle), the warps between
  the Magnet Train's stations (the Pass and `EVENT_RESTORED_POWER_TO_KANTO`); the S.S. Aqua is a gated link
  (Olivine's and Vermilion's ports; the ship's rooms skipped). Each gate is its own bit (`R.G`, kept as they
  are: the graph on disk holds them); src/gb/main.lua's `can(s, key, h)` answers them: `FLAG` (the World's
  `events:objectVisible(flag)` false), `ITEM` (`save.inventory`, an event too for the train), `BADGES` (eight
  Johto Badges), an HM (`FieldMoves.BADGE` + `partyMoveUser`; Rock Smash has no Badge). Coord events and NPCs
  not listed stand nowhere (as on Gen 3). The arrow: the World's camera (`world.camera`, final for the frame),
  `world:zoomScale()`, the playfield's origin (`Playfield.rect` + `Game2.faithfulBox`); none while Tilt or a
  world pipeline draws the field. `World.flyTo` wrapped once per process (`World.__woobOsGps`). Crystal: 2,540
  points, 7,757 ways, 0.6 s to build; a step under 0.1 ms; the arrow no garbage past the field's own 0.2 KB.
  Tests: `tests/gb_test.lua` (Gold / Crystal: Route 29, Ilex Forest's Cut tree signed, Sudowoodo, Surf to
  Cianwood, the S.S. Aqua and its ticket). Driver: scratchpad `gps2_driver.lua` (crystal, `run_drv.sh`).
- **HeartGold / SoulSilver's reader** (`src/gps/read4.lua`): matrix 0 is all the outdoors, so a graph map is a block of
  it (`"B<cx>_<cz>"`, 32 x 32, joined at their borders) or a room (`"M<map>"`); `R.unit(map, x, z)` is the way in from
  the game's own numbers. It has a step of its own (`rec.move`, dispatched by graph.lua): two floors (e = 0 low, 1 high,
  for bridges), 16 on the water; checked against `World:step` over 2 million steps. A warp arrives beside its door or on
  its mat (`wp.ax`, `wp.ay`); a mat or a side door goes off by a step on (`rec.out[i]`, the way), so a player standing on
  one is sent on, not to the other mat. Obstacles: Cut 1, Rock Smash 2, Strength 4, Whirlpool 8, Waterfall 16, Rock Climb
  32, and the story's (`G`: Sudowoodo, both Snorlax, Mahogany's man, Victory Road's Badges, Mt. Silver's, the Cycling
  Road, the Magnet Train, the S.S. Aqua), by the flag or item each goes by. `src/gen4/gps.lua` is `env.gps`: who may pass
  what, a town's spot (its Pokémon Center's door), arrival, the arrow through the field's camera
  (`arrow.lua` `deps.project`). The whole world: 403 maps, about 4,400 points and 12,000 ways, 1.9 s in 3 ms slices, the
  longest about 15 ms. One Safari map has three
  floors where the reader keeps two (34 steps differ there), and magma is always a wall. Tests:
  `tests/gen4_gps_test.lua`; driver scratchpad `hg_gps.lua` (`MAP PX PZ TO LEGS`).
- **The route** (`src/gps/route.lua` Rt): `Rt.set(spec)` (the scene's `specOf`: a town or landmark's middle,
  or the spot; `Rt.spotAt` finds its map and tile from `region.world.maps`; `settle` the nearest tile to
  stand on within `NEAR`) runs a Dijkstra back from the waypoint (seeds: each arrival of its map's walk to
  it) per mode (`solve(surf, hms)`, kept in `sols` until the waypoint changes). `pick`: the player's own
  mode (`deps.can(s, "SURF" | "CUT" | "ROCK_SMASH" | "STRENGTH")`: the badge and a Pokémon that knows it:
  the story's way, the shortcuts their HMs open); else through every HM's obstacle (`Rt.needs`: those the
  player can't use, from the chosen ways' `mk`; the scene's toast `map.route.setHm`); else "surf" (a way
  with Surf) or "none". "here" too; only "ok" keeps it (`mod.save` "gps"). The mode is picked again each
  step (an HM learnt on the way). `Rt.step(map, x, y)` on
  `world.stepped` / `map.entered`: arrived (a town: any map of its section; else `ARRIVE` steps) clears it
  and pushes the `gps` notification; else a walk from the player picks the exit with the fewest steps in all
  (`Rt.target`, an edge's way over it in `dx`, `dy`; under 1 ms a step on Route 119). `Rt.line(region)`: the
  player's walk to it, then each point's successor (`succ`), the corners of each map placed in the region
  (`region.world.byId`), the obstacles on it the player can't move yet (`hn`, `hx`, `hz`, `hk`: their spot,
  or the door of the cave they're in; drawn as signs by the scene's `drawHms`; none for an HM they have), a gap for those that aren't (drawn as faint dots between the two doors, a dark mouth at each,
  never the glow: straight across, it read as a walk through a forest); kept by a key of the player's tile.
  `Rt.chain()` the maps on the way. `Field.flyTo` is wrapped once per process (`Field.__woobOsGps`): any Fly
  clears it.
- **What it costs** (scratchpad `gpsperf_driver.lua`, Emerald, 2026-11-19): the first build ever 1.3 s of
  frames in 3 ms slices (the longest about 6 ms: a big map's layout decoded by the engine in one go), 3 MB kept;
  read back from the disk after that, 2 slices. Layouts the engine hasn't loaded are read by the graph itself
  (`layoutOf` / `readLayout`, a stand-in map for collision.lua's functions, the last `KEEP_TILES` kept): the
  engine keeps every layout it loads, and reading them through `def.midLayout` kept some 30 MB. The walk's
  tables are stamped per walk (`gen`, `DG`, `TG`), never cleared; `breathe` only yields inside the build's own
  coroutine (the walk breathes every 256 tiles, a map's tiles every 4 rows). A step's update: under 1 ms (2 ms
  at most), a few KB while the walk's tables grow, about 0.35 KB once they have; the abilities (`deps.can`,
  whose engine checks make garbage) asked again every `ABILITY_FOR` seconds and on `map.entered`
  (`Rt.refresh`). The arrow: about 0.005 ms a frame. The whole game walking: 21 KB and 3.85 ms a frame with the
  GPS on or off (no difference past the noise). The map: a long line about 0.8 ms more a frame, 20 markers 0.3 ms.
- **The line on the map** (`scene.lua` `drawRoute`, `drawDest`): fetched once a second (`refreshLive`),
  heights once per line, three passes and a light running along it, round joins; the waypoint a beam and
  rings in the line's colour.
- **The field's arrow** (`src/gps/arrow.lua`, Settings `fieldGps`, off by default, and the mod option `fieldGps`:
  `Settings.fieldGps(option)` once a second, whichever changed last, as the theme and text size; settings.lua's
  `toggled()` honours a row's `default`; the row only where `env.gps` is): drawn from `Sh.frame`
  (`deps.fieldDraw`, before the WoobPad option's check) over the field, in window pixels: the player's
  middle from the field's camera (`FieldView._lastCamX/Y`) and where the engine put its world canvas this
  frame (`Renderer.wipeWox / wipeWoy / wipeSx`: the field's zoom isn't the HUD's), the arrow's size
  `max(world scale, HUD scale * 0.55)`. A warp in sight gets a mark bobbing over it.
- Tests: `tests/gps_test.lua` (the cart's own maps: routes, Surf, Fly-only, arriving, the line, the arrow's
  garbage, the markers), `map3d_test.lua` (the menu, markers, unproject, the snap). Drivers: the
  scratchpad's `gps_driver.lua` (`GPS_START`, `GPS_FROM`, `GPS_TO`, `GPS_STEPS`), with `run_drv_shared.sh`;
  delete `mod_cache/woob_os/gps/` after changing the graph's builder.

## The apps tied to play: Bank, Errands, Challenges, News

- **The Bank** (`src/bank.lua`): `main.lua` wraps the engine's `Prize.apply` once per process
  (`Prize.__woobOs = { orig, impl }`, the impl swapped per instance; every gain goes through it:
  prize money, `addmoney`, the Mart, R-Bay, Slots, rewards). What the wallet's cap
  (`Prize.MAX_MONEY`, 999,999) turned away goes to `Bk.overflow` and counts as gained. Interest is
  paid on opening the window: a tenth of a percent per whole day since the last payment, a week at
  most, `DAILY` a day at most.
- **The journal** (`src/journal.lua`): subscribed once at load (`mod.events:on`: `battle.started`,
  `battle.damage_dealt`, `battle.battler_switched`, `battle.fainted`, `battle.ended`,
  `pokemon.caught`, `egg.hatched`, `pokemon.evolved`, `pokemon.level_up`, `map.entered`,
  `world.stepped`, `flag.changed`; `mod.hooks:wrap("item.use")` counts an `ok` answer). A trainer win
  is `result == "win" and not battle.wild and not battle.link` (the battle state rides on the
  payload). A trainer battle is followed in memory from `battle.started` (`battle.player` /
  `.enemy` the leads, `.foeParty` their team): the last `damage_dealt` on each battler id (the
  user's side and species, `move.num`, `typeMult` > 10 super effective, `crit`); a `fainted` is a
  beat (`k` "ko" for theirs, "down" for ours, `t` = `battle.turn`, 1 on the first turn), credited to
  that hit only when it came this turn from the other side (recoil, poison and the like stay
  uncredited). Won, it's a box score (`s.map` at the start, both teams, knockouts each way, the turns,
  `fin` = the last of theirs to fall): a Gym Leader (`TRAINER_CLASS_LEADER` from the game's
  constants, main.lua `leader`) keeps its beats as `d.gym`; others go to `d.wins` (two kept). The
  Badge is `flag.changed` on `FLAG_BADGE0n_GET` turning on (the Gym's script sets it after the
  battle; other flags return before the save is touched); within 15 minutes it marks the Gym's box
  score `badge` with the count. The latest catch is `d.catch` (`s.map`, `mon.level`, `ballId`).
  Weeks start on Monday at local midnight
  (`Jr.localTime`, worked out once a minute: `os.date` makes tables and steps come often). A step
  only adds to a count, never calling `store:set`. A Pokémon without a personality isn't called
  shiny (the engine reads a bare species as shiny).
- **Challenges** (`src/challenges.lua`): the week's set is seeded (`Au.seedOf` and the week) from
  `KINDS` (goals by badges, `when` for hatching and evolving, the swarm one only with swarms on),
  half paying money (`Prize.apply`), half items. `Ch.check` runs on the shell's once-a-second
  `tick()` and tells each goal once (`told`).
- **Errands** (`src/errands.lua`): the board is seeded per six-hour window. `Er.send` takes the team
  out with `St.pickUpMon` (the boxes first, then the party from the back, so no slot moves under it)
  and keeps the Pokémon themselves in `mod.save` "errands", like a GTS deposit. The grade and the
  reward are settled as it leaves (no reroll by reloading). `Er.collect` needs room for the whole
  team and the item, gives EXP with `Daycare.applyExperience` (moves learned silently, no
  evolution), then `Bx.forget`.
- **The swarm** (`src/swarm.lua`): routes are `Encounters._tables` keys ("group:num") whose
  `MapCatalog.mapIdFor` names a ROUTE and that have land slots, sorted; the reachable share grows
  with the badges. The species comes from every land table of the game, not that route's own. The
  `encounter.species` wrapper calls `Sw.encounter` after the chain below it, with its own dice (the
  game's RNG untouched). On the route (`MapCatalog.groupNumFor(ctx.mapId)`), on land, `CHANCE` of
  the time it becomes the swarm at the route's levels.
- **The News** (`src/news.lua`): `Nw.build` at opening makes every story's words (`T.f`), the ticker,
  and marks the time watched (`mod.save` "news"); the journal's moments after it are told once. The
  rookie's stories lead, newest first: `gym` (a lede, then `beats` = `{ mark, text }`, the leads with
  mark "" and each knockout with its turn, the last of theirs told as the finish), `match1` /
  `match2`, `signing`; then `week`. Move names are the game's (`Pokemon.moveName`), Balls the game's
  item names; teams join with `news.list.sep` / `news.list.last`. The latest catch isn't told again
  as a moment, and trainers and Badges are only box scores.
  Place names come from `SaveMenu.locationName` with a session that's only that map (its map name and
  region section blanked); species names lose the ♀ / ♂ the fonts lack ("Nidoran F"). The
  anchor is a sheet per mood, square frames side by side, each cut into quads the first time
  main.lua's `env.anchor(mood)` is asked for it (nearest filtering; nil for a mood with no sheet):
  `assets/newscaster.png` her everyday read (twelve of 32 x 32; 0 at rest, the rest her talking),
  `newscaster-cheer.png` and `newscaster-shock.png` (sixteen each: 0 at rest, 1 and 2 the reaction
  coming on, 3 on the mood held while she talks). The model gives each story its `mood` ("cheer":
  the Gym, a clean sweep, a signing or catch new to the Pokédex, a hatch, an evolution, the week's
  challenges all done, a big week (`WEEK_HUGE`); "shock": the storm, the story's breaking beats,
  anything shiny the rookie catches; nil: the rest, the day's swarm, the TV's outbreak and R-Bay among
  them). The week's story says its tally as it is (`news.week.tr0 / tr1 / trN`, `ca*`, `st*`: none,
  one or how many) and a word that fits it (`quiet` / `steady` / `busy` / `huge`, by trainers beaten
  plus Pokémon caught against `WEEK_BUSY` / `WEEK_HUGE`). The window loads the sheets its stories need as it opens, and
  its close-up draws her at whole pixels as tall as the shot, the frame from `frameOf(art, mood)`:
  everyday, the frames in turn at `TALK_FPS` while the words type (0 otherwise); in a mood, 1 and 2
  at the cut (`LEAD`, before the words start at 0.25 s), 3 on round and round while they type, the
  mood's `hold` frame (`MOODS`: cheer 15, shock 3, her mouth shut) for `HOLD` seconds after they're
  all there (`st.doneAt`, A or the typing's end), then 2, 1 and 0. A white flash for the cut to a new
  story. `st.mood` / `st.frame` are what was drawn (world_test checks each phase with stand-in
  sheets). The window
  types the words out from beginnings made with the story (`linesOf(story, w)`: the body, then each
  beat on lines of its own, `mark` on its first line drawn as a pill (a dot for ""), `indent`; a word
  wider than the line, as Japanese is, broken between letters). Taller than the card, the typing
  line is kept in view (`st.top`), all there it shows the last lines once (`st.settled`), then
  Up / Down and `W.scroll` move it.
- **A legend's battle** (`Jr.legend()`): `battle.started` with `wild` and a species
  `deps.legend(sp)` calls legendary or mythical (main.lua: R-Bay's `Au.tierOf`) is followed like a
  trainer's; `pokemon.caught` during it keeps the Ball; `battle.ended` keeps `d.legend` with the
  result from the engine's outcome (`catch` -> caught, `win` -> down, `lose` -> lost, `run` -> ran,
  `fled` -> fled) and the throws (`battle.battleResults.catchAttempts`, counted by kind, plus
  `usedMasterBall`). The News's `legend` story: a lede, the leads, each knockout, the catch as the
  last beat.
- **The story** (`src/story.lua`): `BEATS` in story order, each the game's own flag or variable as
  its script sets it (found from the cart's scripts; FireRed's have no names, so the map whose events
  reach the script tells which scene it is):

  | Beat (FireRed / LeafGreen) | Flag | The script's map |
  |---|---|---|
  | pokedex | `FLAG_SYS_POKEDEX_GET` | Oak's Lab |
  | mtMoon | `FLAG_GOT_FOSSIL_FROM_MT_MOON` | Mt. Moon B2F |
  | burglar | `FLAG_GOT_TM28_FROM_ROCKET` | Cerulean City |
  | bill | `FLAG_HELPED_BILL_IN_SEA_COTTAGE` | Route 25's Sea Cottage |
  | ssAnne | `FLAG_GOT_HM01` | the S.S. Anne captain's office |
  | hideout | `FLAG_HIDE_CELADON_ROCKETS` | Rocket Hideout B4F (Giovanni beaten) |
  | fuji | `FLAG_RESCUED_MR_FUJI` | Pokémon Tower 7F |
  | snorlax | `FLAG_WOKE_UP_ROUTE_12_SNORLAX` | Route 12 |
  | silph | `FLAG_HIDE_SAFFRON_ROCKETS` | Silph Co. 11F (Giovanni beaten) |
  | giovanni | `FLAG_DEFEATED_LEADER_GIOVANNI` | Viridian Gym |
  | champion | `FLAG_SYS_GAME_CLEAR` | (the Hall of Fame) |
  | ruby | `FLAG_GOT_RUBY` | Mt. Ember's Ruby Path B5F |
  | warehouse / sapphire | `FLAG_DEFEATED_ROCKETS_IN_WAREHOUSE` / `FLAG_RECOVERED_SAPPHIRE` | Five Island's warehouse |
  | network | `FLAG_SYS_CAN_LINK_WITH_RS` | One Island's Pokémon Center (Celio) |
  | beast | no flag: `s.roamer` active (`roaming`), kept once seen | (`InitRoamer`) |

  Ruby / Sapphire / Emerald's:

  | Beat | Emerald | Ruby / Sapphire |
  |---|---|---|
  | chimney | `FLAG_DEFEATED_EVIL_TEAM_MT_CHIMNEY` (MtChimney_EventScript_Maxie) | the same flag |
  | institute | `VAR_WEATHER_INSTITUTE_STATE` >= 1 (Shelly beaten) | the same |
  | orb / orbs | `VAR_MT_PYRE_STATE` >= 1 (MtPyre_Summit_EventScript_TeamAquaExits) | `FLAG_MT_PYRE_ORB_STOLEN` |
  | groudon | `FLAG_GROUDON_AWAKENED_MAGMA_HIDEOUT` (MagmaHideout_4F_EventScript_Maxie) | - |
  | submarine | `FLAG_TEAM_AQUA_ESCAPED_IN_SUBMARINE` (AquaHideout_B2F) | `VAR_SLATEPORT_HARBOR_STATE` >= 2 |
  | spaceCenter | `VAR_MOSSDEEP_CITY_STATE` >= 3 | - |
  | awakened | `FLAG_KYOGRE_ESCAPED_SEAFLOOR_CAVERN` | `FLAG_LEGEND_ESCAPED_SEAFLOOR_CAVERN` |
  | clash | `VAR_SOOTOPOLIS_CITY_STATE` >= 2 (the legendaries' scene) | - |
  | cave | `VAR_SOOTOPOLIS_CITY_STATE` >= 3 (Cave of Origin B1F, Wallace) | `VAR_SOOTOPOLIS_STATE` >= 2 (Steven leads the way) |
  | rayquaza | `VAR_SKY_PILLAR_STATE` >= 1 | - |
  | calm | `VAR_SKY_PILLAR_STATE` >= 2 (Rayquaza's scene in Sootopolis) | `FLAG_LEGENDARY_BATTLE_COMPLETED` |
  | champion | `FLAG_SYS_GAME_CLEAR` | the same |
  | lati | `FLAG_LATIOS_OR_LATIAS_ROAMING` (the TV report) | the same |
  | frontier / tower | `FLAG_SYS_FRONTIER_PASS` | `FLAG_LANDMARK_BATTLE_TOWER` |

  The team and the legend by version (Ruby: Magma, Groudon; Sapphire: Aqua, Kyogre; Emerald: both).
  `Sy.check` runs on `flag.changed` for a watched flag, on `map.entered` (variables send no event)
  and on `save.loaded` (only when the loaded save is the session in play: FireRed / LeafGreen's quest log fires it
  while the last save's flags are still the session's); never per frame. A beat seen for the first time gets `Sy.now()` and the newest
  of a check a "story" notification (its headline from `Nw.storyHead`); the save's first check keeps
  what it already had at 0, quietly (`mod.save` "story" `{ init, seen }`). `Sy.crisis` is
  `FLAG_SYS_WEATHER_CTRL` (set at the Seafloor Cavern, cleared by Rayquaza / the Cave of Origin's
  battle); `Sy.roamer` is `s.roamer` (`species`, `map`, `active`), the same the Pokédex's Area shows.
  The News tells the crisis, then the beats reached since it was last watched (three at most), else
  the latest, then the roamer; the words are `news.story.<id>` (Ruby / Sapphire's own for `cave`
  and `calm`: `caveRs`, `calmRs`; FireRed / LeafGreen's `championFr`), each given the names `STORY`
  lists in order.
- **The engine's `flag.changed` names a flag from FireRed's table** whatever the game
  (`Flags.NAMES[id]`), so on Ruby / Sapphire / Emerald the name is wrong. main.lua's `flagEvent`
  looks the id up in the game's own table (`Flags.active(session).NAMES`) before the journal (a
  Badge) and the story see it.
- **Words:** type names are `type.<id>` (the game keeps them six letters long: "PSYCHC").

## The PokéNav's apps

- **The Phone** (`src/phone.lua`): Emerald's contacts are `MatchCall.buildList` entries
  (`entryNameAndDesc`, `entryTrainerPic`, `mapName`, `showRematchIcon`, `shouldDoNearbyMessage`, the
  check page's `entryFlavorText`); a call is `entryMessage` (the game's side effects: rematch
  requests, flags), made text through the PokéNav's `Screen.messageIr` and `TextIR.toPlain`.
  Indoors the game answers `gText_CallCantBeMadeHere`. Ruby / Sapphire: `rs.pokenav.data`
  `trainersEyes` with `Gfx.manifest("pokenav_detail")`'s descriptions, `canCall = false`. Pictures:
  `trainer_pic.front(pic)`. Emerald's special contacts with none (`entryTrainerPic` -1), picked by
  their header's name text (`OWN_PIC`): Mom, Scott and Mr. Stone are `assets/mom.png`,
  `scott.png` and `mrstone.png` (Wooble's, through `deps.image`), Prof. Birch the new-game speech's
  (`rse.scene_kit`'s `Kit.manifest("birch").pics.birch`). Anyone still without one gets their initial. Recents (30) and favourites in `mod.save` "phone".
- **A call's screen** (`src/apps/phone.lua` `drawCall`): `DIAL` seconds ringing, then the picture
  moves up into the header over `SHRINK`. The words (the caller's own "NAME:" taken off the front)
  are cut at the game's pages (`toPlain` joins them with a blank line) into bubbles of at most four
  lines, made only when the width changes (`buildBubbles`). Each line keeps its typed-out
  beginnings, one per letter (UTF-8, not bytes), so the typewriter (`CPS`, after `TYPING` seconds
  of "...") draws without making strings. The newest bubble grows a line at a time; when the
  stack grows, `cl.lift` puts it back down and it glides up. A replay from Recents opens already
  answered. The hang-up handset is `env.glyph` (the desktop's `phone` glyph, turned).
- **Field calls:** `Sh.wrapCalls` wraps `MatchCall.startCall` (not a script's) and keeps the
  chosen message (`selectMessage` wrapped); when the call window ends, `main.lua`'s `onCall` logs it
  (`Ph.incoming`: the Phone's Recents; no message chosen = declined, kept with the contact's `key`). No
  notification: the player has just had the call on screen.
- **The call itself** (2026-12-14, `src/fieldcall.lua` Fc, option `fieldCalls`, `X._test.calls`; Emerald only: Ruby /
  Sapphire have no Match Call): `CallWindow.start` wrapped once per process (`__woobOs`, `impl` per instance), the one
  door every call comes through: a trainer's (`opts.message`, run by `StepEvents`' queue; who it is left by
  `Sh.wrapCalls` in `wrap.trainerId`) and a script's `pokenavcall` (`opts.text = { ir, ctx }`, the VM held on a
  `nativePoll` that `onDone` sets).
  - A stack layer (`woob_call`, `hideBelow = false`) holds the field as the game's window does; the engine feeds its
    `update` / `handleInput`, the shell draws it (`Sh.frame`, before anything else of ours) with `K.place`, in the
    game's own pixels, above a phone's touch buttons (`Sh.touchArea`); `Sh.pointer` gives it taps.
  - **The game is told a call is over exactly once.** `finish`: layer off, then `onDone`. Any error in our draw,
    update or input, or a call never drawn for 2 s: `fall` hands the same opts to the game's own window (words
    already chosen kept: choosing them can arm a rematch). Our layer gone with the same session: `onDone`; with
    another session (a reset, a load): dropped, nobody to tell. `tests/call_test.lua` runs each, and every
    `pokenavcall` text in the cart through the engine's own `fieldMessage`.
  - A script's call is the story's: Accept alone, B shakes the banner. A trainer's words are chosen on Accept only, so
    a declined one changes nothing but the time until the next.
  - Who: `Ph.callerOf(s, trainerId)`; a script's by the name its words open with (`Fc.parse`), looked up among Match
    Call's headers (`Ph.callerNamed`). `Ph.bounds(pic)` finds the person in the picture, for the tile.
  - `Ph.wordsOf(ir, ctx)`: the words with the game's `scroll` as a new line, not a page. `pagesOf` puts the game's short
    pages together, whole, up to three lines.
  - `Ph.picture` never keeps a Canvas (a sprite mod's `TrainerPic.front`): a window changing size wipes it, and its
    owner paints it again only when asked.
  - OmniUI (another author's) hides the game's call window and draws none: with it on, ours is the only one seen.
- **Condition** (`src/condition.lua`): `mon.contest` read directly (the engine's
  `Pokeblock.contest` writes a table when it's missing); the search is our own sort over the party
  and `Bx.boxMons`; `feed` is `Pokeblock.feed` then `tryClear`, refused at sheen 255 (as
  `use_pokeblock`). The radar's fill is a kept 7-vertex fan mesh (`setVertex` per frame). The window is
  the kit's glass (`K.backdrop` lit by the chosen one's best two conditions' colours, the searched one
  first, eased in `lit`; `K.glass` for the list, buttons and the Pokéblock case, smoked `SMOKE` at 0.74
  for the chart; `K.glassSwitch` for Party / Search).
- **The takeover** (`src/pokenav.lua`, installed at `Sh.ready`): each module's `new` wrapped once
  per process (`__woobOs`).
  - **Emerald:** a stand-in screen whose `open()` calls `Sh.openFull(app, session, onClose)`
    (the full-screen host with `opts.chrome`: a "< PokéNav" toolbar). Its `callback` returns 0 while
    the app is up, then a loopTask that runs the original's way out (fade, `slideHeader(false)`,
    `hideLeftHeaders` unless it's Condition's), then the original's menu id. Hoenn Map, Ribbons and
    the search's results are stand-ins too (the search opens Condition with `ctx.resume` on that
    condition). The tutorial's forced call (`shell.mode ~= NORMAL`) stays the game's. No Fly from the
    Map while it's over the PokéNav (`flyCheck` with `ctx.mode == "pokenav"`).
  - **Ruby / Sapphire:** a feature object whose `frame` opens the app and returns `"exit"` when
    it closes; Trainer's Eyes only when the game's own list isn't empty.
  - Settings' `pokenavApps` off (or the Desktop option off): the game's screens.

## The Game Boy games

Red / Blue / Yellow (Gen 1) and Gold / Silver / Crystal (Gen 2) are Lua ports like Gen 3: screens are
states on `game.stack`, the save is plain tables on `game.save`. `main.lua` returns into
`src/gb/main.lua` on generation 1 or 2; Gen 3's code is never loaded there.

- **The seam:** `src/shell.lua` takes `deps.host` (`src/gb/host.lua`): `push` / `pop` / `has` a state on
  the game's stack (it updates on top; the shell's `render.hud` draws it), `free` (Gen 2: nothing on the
  stack and the world taking menu input; Gen 1: the overworld on top, no warp, fly, script or text),
  `se` (the Gen 3 sound names mapped to these games'), `hold(reopen)` / `tick` (a game screen opened
  over the desktop: the desktop back once the stack is as deep as before), the START rows (the
  `ui.start_menu.items` hook, before SAVE).
- **Oak's parcel (Red / Blue / Yellow; `src/gb/parcel.lua`, 2026-12-05):** his talk (the engine's
  `data/scripts/oaks_lab.lua` / `oaks_lab_yellow.lua`, as the cartridge's) asks `check_dex_owned 2` (Yellow:
  then the rating) and `check_item POKE_BALL` (then "come see me sometimes") BEFORE it looks for the parcel.
  The game can't get there with the parcel in hand; ours can (the Mart app's Poké Balls, R-Bay's / the GTS's
  Pokémon), and players were stuck without the Pokédex. The two verbs are wrapped once per process
  (`Commands.__woobOsParcel`, at game.ready; the runner resolves each row through the live `Commands` table):
  the engine's answer first, a yes turned to a no only while `Pa.waiting(ctx)` -- the map's id `OAKS_LAB`
  (its def's label is "OaksLab": the first try matched the label and passed headless, failed in the game),
  the parcel in the Bag, the lab battle fought, no Pokédex yet. A new app that hands out items or Pokémon
  early: grep the engine's `data/scripts` for `check_item` / `check_dex_owned` gates first (2026-12-05: only
  Oak's). gb_test walks the real talk's rows; driver scratchpad `parcel_driver.lua` (the fix off, then on).
- **Gen 1's key items go into the PC (2026-12-05):** Red / Blue / Yellow keep everything in ONE Bag of 20 slots
  (`Bag.capacity`), and the game's own PC (`src/ui/PlayerPC.lua`) stores key items and HMs, one at a time --
  only tossing them is refused. `src/gb/items.lua` refused the deposit as Gen 3's model does, so with our Items
  in the PC's place a late-game Bag (rods, keys, the Flute, the Scope, five HMs ...) could never be emptied:
  no room for the Secret Key (the Mansion's item ball), a drink for Saffron's guards, an HM. Rows carry
  `storable` (important, Gen 1): `Inv.deposit` and the window's A / SELECT on the Bag's side let those through;
  Gen 2 (its own PC keeps the Key Items pocket and HMs) and Gen 3 are as they were. The owner's install has
  WoobleDex's Bigger Bag (300 slots: `src/gen12/bigger_bag.lua` there), which is why it never showed locally --
  a driver that needs a full Bag there can't have one; gb_test fills the engine's own 20.
- **Checkpoints checked in the game (2026-12-05, Red and Yellow, WoobOS on):** the Secret Key picked up and
  Cinnabar Gym's door with and without it, Saffron's guards (turned back; a drink taken at the step and by
  talking), the old man's catching lesson (the game's own battle; it waits on A at "Wild WEEDLE appeared!" as
  the game does), the Poké Flute's USE on Snorlax through the modern Bag. Scripts' item checks on every game
  were listed against what the Mart app sells (Gen 2 and Emerald: none; FireRed / LeafGreen's one Poké Ball
  check is the "out of Balls" one after the Pokédex). Driver scratchpad `gates_driver.lua` (`GATES="store key
  door guards oldman flute"`).
- **The PC:** a carrier state the game pushes for its PC menu; its first update opens the desktop; log
  off answers the game. Gen 2 through the screen registry (`Gen2CenterPcMenu`, `Gen2ItemPcMenu` with
  `house`: the bedroom, whose `onClose(changed)` makes the script reload the room after decorations
  moved); Gen 1 by wrapping `OverworldState.openPC` (the which-PC menu has no screen id) and the bedroom's
  `PlayerPC` (`direct`). The game's own menu is a registry fallback when ours fails.
- **Models:** `src/gb/*.lua` keep their Gen 3 counterparts' interfaces, so every window in
  `src/apps/` is the same. The shared models (`src/bank.lua`, `auction.lua`, `slots.lua`, `gts.lua`,
  `errands.lua`, `challenges.lua`, `journal.lua`, `swarm.lua`, `news.lua`) take `deps.port`
  (`src/gb/port.lua`: money, items, species, making and giving a Pokémon, experience, trades) and fall back
  to their Gen 3 code without it. Species, items and moves are the games' string ids; types are shown
  as Gen 3's numbers (the pills' colours). Shiny: Gen 2 by DVs, never on Gen 1.
- **Pictures:** `src/gb/art.lua` bakes each icon and front picture once into a canvas in colour (Gen 2
  through `GbcPalette` and the species' palette, Gen 1 through the palette shader), padded to one box.
- **Items' pictures:** these games have none. With a Gen 3 game imported too, `src/gb/gen3_icons.lua` (Gi,
  `env.gen3Icons`) draws Gen 3's: Emerald's sheet (24 px icons, one every 24 rows, by item number), else
  FireRed's / LeafGreen's files (one per item number), read with `CacheFs.readAt` from that version's own
  cache (`GameVersion.cachePrefix(v)` + the path the engine's `CacheContract.requiredFiles(v)` lists: the
  sheet, or the Bag's `manifest.lua` beside `icons/`). Never through Gen 3's engine modules: the engine
  refuses a mod `src.*.game3.*` on a Game Boy game (`crossGenerationDenial`, Loader.lua), so the item
  numbers are the module's own `GEN3` table (made once from the engine's Emerald item constants; Gen 2's
  Berries as the Gen 3 Berry that does the same), a TM / HM by its move's type (`TM_OF_TYPE` /
  `HM_OF_TYPE`: Gen 3 has no Bug disc). No match, or no Gen 3 game: `src/gb/main.lua`'s tile (the pocket's
  colour and a picture), remembered per item (`t.gen3 = false`). Headless there's no `love.image`: tiles.
  Driver: scratchpad `gb3icon_driver.lua` (`NO_GEN3=1` hides the Gen 3 caches).
- **The Pokédex:** the START menu's `PokedexMenu` / `Gen2PokedexMenu` registered as a carrier that opens
  ours full screen (`Sh.openFull`).
- **Gen 2's own screens as apps:** Decorate pushes `Gen2DecorationMenu` from the bedroom's desktop and
  marks the carrier `changed`.
- **The Pokégear** (the mod option `pokegear`): one screen id, `Gen2Pokegear`, serves four callers with
  different contracts, so ours (registered in `src/gb/host.lua`, a carrier like the PC's) branches:
  `opts.fly` (`World:openFlyMap`): our map in Fly mode (`Sh.openMapScreen`), only the game's own points
  (`opts.fly`'s spawns: `Model.flyOnly`), a pick answers `opts.onFly(spawn)` and the World pops;
  `opts.townMap` (the walls' map): our map, popped by us then `opts.onClose()` (START: the game's own in
  ours' place); the START menu's: `onClose()` and WoobPad (rare: the START row is WoobPad's,
  `H.startRows` swaps the `pokegear` row while the option's on). Anything else, or a failure, builds
  `src.ui.gen2.Pokegear` directly (never through the registry). The wall radios (`Gen2MapRadio`) are
  ours too: the game's `MapRadio` built off-stack only to resolve its station, our Radio full screen
  (`Sh.openFull("radio", ..., { station })`), then pop and `opts.onDone()`.
  - **The off-stack Pokégear** (`H.gear()`, made fresh each time so it knows where the player is) runs
    the game's own card code for the Phone and the Radio: nothing copied.
  - **Phone** (`src/gb/phone.lua`, the Phone window unchanged but for live calls): the phone book from
    `src/core/gen2/Phone.lua`; a call is `gear:callContact`, so the signal check, the ring and the
    one-line answers are the game's, and a call that connects runs the contact's script
    (`Game2:runPokegearCall`). Its text boxes are pushed over our window and hidden under it: the live
    call mirrors the box on top (the page's lines so far, a YES / NO box's labels and cursor) as bubbles;
    the buttons go to the game's boxes; a tap is `mod.input:tap("a")`.
  - **Radio** (`src/gb/radio.lua`, `src/apps/radio.lua`; the window: now playing (artwork from the
    station's `EMBLEM`, `Rd.featured()` = the radio's `vars.species` on Oak's talk / the Pokédex Show,
    `Rd.lucky()` = `data.luckyNumber`), the transcript (`Rd.history(i)`: the game radio's `log`, the last
    12, cleared when its log starts again), presets (the tuned one eased wider), the tuner; station
    names and lines carry the game's `<PK><MN>` as the kit's `K.PKMN`): `gear.tuningKnob` / `tuneRadio` / `tickRadio`
    (60 steps a second of the clock) / `stopRadio` (which leaves the music as the game does: a station's
    song becomes the map song, so March / Lullaby and the Poké Flute keep their effects). A wall radio's
    station runs `Pokegear.Radio` directly. Station names are the registry's, their codes made words.
- **The 3D map's Fly on Gen 2:** places carry the spawn of a visited fly point (`FieldMoves.flyPoints`
  for the region); `Model.flyCheck` = a party Pokémon with FLY and `FieldMoves.flyFromMenu`'s answer
  (badge, outdoors); `Model.flyTo` = `World:flyTo(spawn, mon)`.
- **The 3D map** (`src/gb/map3d.lua`): each region's outdoor maps (Gen 2 environment TOWN / ROUTE,
  Gen 1 the OVERWORLD / PLATEAU tilesets) placed by their connections from its town (north / south:
  `offset` blocks across; east / west: down), 16 px squares classed from Gen 2's collision bytes
  (`src.world.gen2.Permissions`) and tile palettes (a block with roof tiles a building, green a tree,
  Johto's brown big tree by its tiles, brown or grey rock, the rest low walls) or Gen 1's lower-left
  tile (walkable list, grass, water, doors); buildings from the doors' fronts; colours from Gen 2's own
  day palettes, Gen 1's our own. `src/map3d/world.lua` made with no engine lends the classes, the
  heights' constants and the coarse terrain; render.lua and scene.lua draw it unchanged. Gen 2's Kanto
  is a region of its own (no road joins it to Johto), shown once a Kanto town's been visited.
- **In-engine:** Gen 2 runs rewrite the engine's `options.lua` (a seed): back it up and restore it. The
  engine itself makes 30-120 KB of garbage a frame in the field and its own menus; measure ours as the
  difference (the pad, the Map: none over the engine's).

## API 3 (2026-12-30)

The engine's portable mod API (its `docs/modding.md` "Portable API 3", `docs/mod-api-ds.md`), on every game we run on.
Its events and hooks give a listener the same record whatever the game: species, moves and items by string ids, stats
named alike, a battler's `side`, and the game's own fields copied into `native`. What a hook changes goes back through
the engine's own checks.

- **Every event** goes through it, and every hook but the ones in `DIRECT` (`src/api3.lua`): the per-frame ones, whose
  arguments it passes on as they are at 4 to 5 KB of tables a frame; `script.command`, where a copy of the running script's
  context isn't the one running; `ui.start_menu.items`, where it wraps every added row's `onSelect` and calls it without
  arguments, which breaks an API 1 or 2 mod's row that ours merely passed on (worth a PR to the engine).
- **Our models keep the game's own ids.** So a listener reads `mon.native` for what it stores (`own` in
  `src/journal.lua`, `species` in `src/gb/play.lua`, `spOf` in `src/gen4/play.lua`) and never compares a payload's
  Pokémon with one of the game's by identity: it's a copy. `Sw.hook` answers `encounter.species` with the string id.
- **Ids that differ**: Gold / Silver / Crystal's `FARFETCH_D` and `MR__MIME` are `FARFETCHD` and `MR_MIME` in API 3 (`OWN`).
  HeartGold names maps (`ROUTE_33`), where we go by number: `Pl.mapKey`; its species' ids are spelled from the cart's
  names: `Gd.speciesId` / `speciesNumber`.
- **`mod:supports(surface, name)`** before anything optional, not the generation (`A.supports`).
- **For other mods**: `exports.apps` and `exports.boxes` are the same on every game.

Test: `tests/api3_test.lua [game]` (the real loader, on Gen 1 / 2 / 3) and `tests/gen4_models_test.lua`'s "API 3" checks.

## Staying out of the story's way (2026-12-31)

What was read for it: every HeartGold script's commands, Black / White's `Story` / `Apps` / `Profile`, and each takeover's
way back to the game. The rules, for anything added later:

- **A Pokémon of ours joins the party only when `Sh.receiving()`**: the player free in the field, or at our PC or pad.
  Scripts count the party, talk, then give (`Loan.command` returns silently at six); a battle or a contest puts a kept
  party back over whoever came meanwhile (Gen 4 `BugContest.finish`, Gen 5's Subway / Institute, Emerald's
  `loadPlayerParty`; Gen 2's `returnMons` appends, so seven). `Au.settle(s, now, wait)`: a win stays a bid, asked again a
  second later. A new automatic gift goes the same way.
- **`Sh.lent(s)`**: the party is only part of theirs. `H.lent` (Gen 2's `bugContest.stash`; Gen 4's `p.contest`, the Safari
  Zone, the Union Room), Emerald's `frontier.challengeStatus` through `deps.lent`. No WoobPad (`Sh.openWatch` refuses, so a
  banner's tap does too, and `H.startRows` leaves the game's Pokégear), no deliveries; on `save.loaded` it's asked of the
  save loaded.
- **`H.begun(s)`** (the DS games): the apps that give things (`Apps.hold`: Mart, R-Bay, Casino, GTS, Errands, Challenges)
  wait for it. Gen 4: a Pokémon and the Pokédex (Elm's script takes party slot 0 for the starter, `Starter` writes it).
  Gen 5: `stage >= 5` (`Profile.valid` refuses a save with `balls > 0` before it, and anybody in the party before the
  gift box). `Apps.held(id, ctx)` stops a notification opening one early.
- **What the game's PC does after itself, ours does too**: HeartGold's Bill rings about full Boxes
  (`Phone.checkBoxes` at log off).
- **A question taken away is answered** (`job.abandon`): no nickname, and the script or battle goes on, unless it's
  another game by then.

Read and found safe: the DS PCs' scripts set no flags; no HeartGold script waits for the Pokégear to be opened (Emerald's
PokéNav lesson does), forced calls and a ringing one stay the game's; Fly and wall maps answer as the game's; choosing a
Pokémon for a script answers "nobody" when put away; catching lessons keep the game's own menus; none of our prize TMs is
one a Unova script gives, and the game keeps one of each.

## Black and White (2026-12-31)

Branch `gen5`, made from `gen4`. In beta as below, on the same wiring: `src/ds/main.lua` takes a generation's parts from
`src/gen4` or `src/gen5` by the same file names. `OWN` there is what Gen 5 has so far and `HAS5` its options; a part that isn't
there leaves the game's own screen. Engine modules are `src.core.game5.*` only (`game4` ones are refused a mod here).

- **The host** (`src/gen5/host.lua` over `src/ds/host.lua`): the same stack of mod screens. `H.playing` goes by
  `game.background`: there's a player table on the title too. `game.options` is the options MENU here; the options are
  `game.host` (`H.options()`, and `H.optionsGame()` for the shared readers).
- **Everything on its PC** (`src/core/game5/menu/Mail.lua` `front`) has an app: Boxes, Mail, the Hall of Fame with the
  first-clear team under it (`first`), the Professor's PC (`src/gen5/prof.lua` for `src/apps/oak.lua`: the engine's
  `DexEvaluation.report(g, 1)`, its words bank 281), and the Help System (`src/gen5/help.lua` for `src/apps/help.lua`: the cart's topics `a/2/2/3`, its
  words bank 62 with the small screen's line breaks undone by `Hp.blocks`, its pictures `a/2/3/1` through `Px.picture`, what was
  read in the save's own `help`; the game's own screen, `H.help`, only where ours didn't load). The Battle Box is a side
  of our Boxes: places of `loc` "battle" in `src/gen4/boxes.lua` over `store.battle` / `store.battleLocked`
  (`src/gen5/boxes.lua`, the save's `battleBox`: up to six, packed, no mail; `locked` while it's entered in a competition: nothing
  in or out, no item changes hands), the window's `st.tray` ("party" | "battle", hits `A.TRAY`), its own icon opening the
  same window with `opts.tray`. The game's own (`H.battleBox`) only when our Boxes can't be made.
- **Events are coroutines** (`game:event`, `game:resume`), and the game's screens run in them. A PC anywhere is
  `Apps.pc(g)` inside one: ours opens the desktop there and yields (`waiting`), resumed with a function to run one of the
  game's screens in the same event (`H.run`), or with nothing once logged off. From WoobPad there's no event: `H.run`
  begins one, and puts the field menu back after it.
- **WoobPad**: the field menu has six keys at most, all taken from the Trainer Card on, and a mod's extra row goes under
  OPTIONS. So `Menu.press / tap / draw` are wrapped for SELECT and a button at the foot (88..136: EXIT is before it, the
  Ready list's Y after).
- **The apps** (`src/ds/apps.lua`, both generations'): most of a Gen 5 model is Gen 4's. `OWN` says which: `true` its own
  file, `"gen4"` Gen 4's as it is, `"over"` a file that is handed Gen 4's (`return function(under) return function(H, ...)`)
  and changes what differs. Gen 4's files take those differences as hooks (`own` / `deps.own`): `data.lua` (text banks,
  money), `items.lua` (pockets), `boxes.lua` (`store`, `sheet`, `hasMail`), `dex.lua` (`FIELD`, `WORDS`, `moves`, `where`,
  `forms`, `partner`), `port.lua` (`Gd.EVOLUTIONS`). A Gen 5 path must never reach a `game4` module: the test's `H.engine`
  refuses them.
- **A Pokemon's record** has `id` where Gen 4's has `species` (shared code: `mon.species or mon.id`), `status` 1..6, stats in
  the order HP, Attack, Defense, Speed, Sp. Atk, Sp. Def, `ivs[1] == iv`, EVs to 510 in all. The engine checks each one as
  a save loads (`game.battle:valid(mon)`, `Profile.valid`): a wrong `maxHp` is a refused save, so anything that changes
  EVs, level or form goes through `Port.restat`.
- **Boxes**: 24, or a save's own `p.boxCount` (8 / 16 / 24); sparse tables of 30. Naming one is the game's own screen,
  through `ctx.over` and `H.run`.
- **The Pokedex** (`src/gen5/dex.lua`): the cart's own files (`a/0/1/6` personal, `a/0/1/9` evolutions, `a/1/2/3` Egg moves),
  wild tables through `R:wildSlots(area, method, season)`: a row names its season only when the tables differ by it.
- **Pictures** (`src/gen5/art.lua`): the engine's battle actor, a stage of ours struck after a dozen Pokemon (it keeps every
  pose it has drawn). A pose drawn the first time makes garbage once, up to 10 ms; after that 0.02 KB a frame.
- **API 3 hands events over as records**, the game's own Pokemon in `native` (`src/gen5/play.lua`).
- **The modern menus** (`src/gen5/menus.lua`, `party.lua`, `bag.lua`, `offscreen.lua`). Every way in is a function that
  yields in the game's event (`Game5:menuAction`, `Apps.open`, `Member.pick`, `Entry.pick`, `Collectors.pick`, `Bag.sell`,
  `Summary.open / pick`), so each is wrapped (`Mn.wrap`) and `Mn.ask` yields there until our window closes, then returns the
  answer; one that can't open runs the game's own. While it waits the game's `mode` is the field's (or its menu's): a
  screen that has just closed leaves "services" with nothing in it, and drawing that stops the game.
- **The game's scripts off the screen** (`offscreen.lua`): `Apps.useItem`, `Member.hand / open`, `Mail.held` and
  `Moves.use` run unchanged in a coroutine of ours against a stand-in game (`ghostOf`: reads go to the real one, writes
  stay on it). Each yield is read: `say` / `ask`, a `service` with `line`, `rows`, `learn`, or a pause passed at once. An
  evolution or a letter needs the real game: `Mn.outside(fn, done)` takes ours off the stack (`H.cover`), runs `fn` in the
  waiting event and comes back. A field move's refusal is found by letting its script run to its first pause, unheard.
- **In a battle** (`battle.lua`): the battle has a coroutine of its own and stops at each choice (`b.mode`; `b:advance(answer)`,
  nil = back). `Mn.tick` opens ours when `Bt.panel()` finds one (never `Mn.ask`: nobody yields for us), and `Bt.done` answers
  once it has closed. An item for one of the team is up to three answers (item, who, which move), given together at the end.
  `b.allies` / `b.enemies` are nil in a single battle. Who's out is told per card (`isOut`), not by place: beside a partner
  the list is theirs between ours (`b.roster.order`, 7 to 9 theirs). The match-ups go through `Rules.multiplier` with a
  stand-in whose ability is -1, so an Ability is never given away. A link battle, a Battle Video and the lesson stay the
  game's (`Bt.panel` is nil). Once `b.mode` is "done" a script's wraps work again: an evolution's new move.
- **The battle UI** (`battleui.lua`, Gen 4's window and view): `View.draw`, `Controls.trainerBalls`, `Controls.tap` and
  `Battle.press` are wrapped once. While the battle asks, the game squeezes its picture over the lower screen's buttons:
  ours draws `View.draw(..., 1)`, the whole field. Boxes 0 / 2 / 4 are ours and 1 / 3 / 5 theirs, in the rows
  `Gauge.row` gives; a rotation battle's back ones are dimmed. With three a side they're `m.trio`: 78 x 18, the paper at
  42% and what it wears at 62% (`SEEN` / `WORN` in the view), as the games' own boxes barely cover the Pokémon under them;
  the one aimed at (`m.aim`) has its paper whole. Whom a move is for has its own page (`readAims`, "The battle UI" below); a
  tapped move is aimed within the same press, so `impl.key` keeps which one it was (`picked`) first. A box's size is `V.sizeOf(m)`, never `V.SIZE` by hand. The Shift / turn keys are the cursor's 5 and 6
  (`ask.extras`, drawn by `V.menu`), a command that can't be had is `ask.dead`. `Formation.prompt` builds its words anew
  each time (0.7 KB a frame), so it's kept for half a second. The cart's small PkMn is two letters: ours is `K.PKMN`.
  Two screens shown, a link battle, a Battle Video and the lesson stay the game's.
- **The touch battle panel** (`battlepad.lua`, the shared page): reads through `Bu.peek`; the battle UI's wraps hand it the
  keys, the taps and the picture, whether that option is on or not. The page gained `m.dead`, `m.extras` / `m.nExtras`
  (ids 5 and 6, beside BACK) and `m.cols` 3 with six targets. A target's place is `Formation.panel`'s, its answer the
  index in `b.picks` (1 for a move that reaches them all). BACK from a target is the commands: the game's own way.
- **The shops** (`realshop.lua`): `menu.Shop.run(g, offer)` waits in the clerk's event, so it's a `Mn.ask` with an opener of
  its own (`Rs.open`). Shelves by the item's pocket; a TM is one each and sold out once owned. Counters for Battle Points,
  and any that can't be read, stay the game's.
- **The trainer card** (`trainercard.lua` over Gen 4's, whose `cut` / `put` / `grouped` it uses): `TrainerCard.open` in the
  event. The portrait is a screen of `a/0/4/0` in the rank's palette, a Badge one of its objects (`Px.cell`). Striaton's
  leader goes by `p.starter`, Opelucid's by the version. Its pictures are kept per card: asking for them each frame made
  1.2 KB.
- **OPTIONS** (`options.lua`, a port for Gen 4's): the controller is `src.core.ds.Recomp` on both. `Go.open(done)` hands the
  model back once closed and `menus.lua` does the rest by `model.how`. The Unova row puts its page straight onto the
  controller, past the rows' shelf: `menu.recomp` must be ours by then, and the game is on its "options" mode while a page
  of its own is up. From the Ready list the game makes its controller and yields: `Recomp.new` is wrapped, ours runs inside
  it, and `Mn.tick` answers the yield that follows.
- **The nurse** (`pokecenter.lua`): the engine plays no healing machine. `Services.heal` runs between two of her lines, so
  the probe is a clock started there (`probe.install`), a ball each 0.45 s, over the line that follows.
- **The scenes** (`scenes.lua`, a file of its own): `Evolution.run` and `Story.nickname` wait in the event on a fade that
  never ends (`hold`: mode "fade", `duration` huge; `blackHold` for an evolution, `cover.view` for what else is under), and go
  on waiting if something resumes it early. The engine asks no nickname after a catch: our page comes in as the battle
  fades (`Scenes.cover(g, "battle")`), for a first catch alone (`DSHooks.caught`'s `isNew`), and never for one another mod
  took. A move to forget is `Mn.forget`: the window under the scene, or one of its own.
- **The dialogue boxes** (`dialogue.lua`, the shape of Gen 4's): the game's `message` and `confirmation` are locals of
  `View`, drawn from `g.mode`. So the picture is drawn with a mode it has no words for: put in after `DSRender.begin`, the
  game's own back at `DSHost.hud`, before anything else looks (and after `View.draw`, should it fail). Both screens, a
  scene, a save or anything but the field: the game's. What's said is caught at `Game5:say` and paged as the game does
  (two lines at 232), so the box keeps one size; the count shown is the game's own (`printTime * printRate`). Who speaks:
  the last `Text:get` of the story's files, read again from a `Text` of our own with no translation in it, for the
  "Cheren: " the cart puts first; else the actor in `g.speaker`: a trainer's class (`a/0/9/2`, byte 2), then the model.
- **The title menu** (`title.lua`): the engine's mode "titlesave", over the background of the same name. `Game5:press` is
  kept for the page while it's up and the page's choice is that press itself, without its sound; the game's own question
  before New Game is answered by a `g.ask` of ours for that one call. After CONTINUE the background stays "titlesave" with
  no `g.continue`: the season's card, the game's. Going back to the title loads every mod afresh: a driver must fetch
  `exports._test` again.
- **The New Game screens** (`newgame.lua`): the backgrounds "intro", "selector", "gender", "name". Juniper is the picture
  the game's own drawing has just made (`intro.image`, it's running underneath); the boy and the girl are the pictures of
  its turning model (`int_main_m.2` / `_f.2`, both loaded by a pose at its halfway frame); Cheren and Bianca its cells.
- **Touch START and SAVE** (`startpad.lua`, the engine's field menu and `SaveWindow` in start_menu's and save_menu's shape,
  as Gen 4's): hidden as the dialogue is, a mode it has no words for between `DSRender.begin` and `DSHost.hud`; the menu's
  last ticks and the fade that follows it are hidden too when the menu was ours, and so is the menu under WoobPad. The
  save is written in the very answer to its question, so that answer waits until "Saving" has been drawn. A tap has our
  sound: the game's own is kept quiet for that press.
- **START's Pokedex** (`menus.lua` `dex`): choice 3 of `Game5:menuAction`, and of `Apps.open` from the Ready list.
- **The 3D map**: `src/gen5/map3d.lua` (the model: one region, "unova", 58 x 54 units of 16 squares; the 61 Town Map
  places) and `src/gen5/map3d_land.lua` (the land: the engine's own `field.Scene` decodes each block, we lay its meshes
  and pictures out again as one solid and one see-through mesh a block over array images, with the hour's four lamps).
  It takes about a second, in slices, and is made again when the season changes. What lies on a matrix of its own
  (Castelia, the bridges, Black City / White Forest, the League, Anville Town) is fitted in by `INSETS`; `trim` leaves
  out their painted skies and their own sea. The gaps of the big matrix, blocks 104 / 204 (nothing but trees) and 106
  (sea), are never drawn: "The land between" below. Under it all lies one more sheet of sea (`DEEP`): some blocks have holes.
  `Mn.wrap(TownMap, "open")` in `src/gen5/menus.lua` answers Fly and the Bag's Town Map with a place, as the game's own
  does. Test `tests/gen5_map_test.lua [black|white]`.
- **The GPS** (`src/gps/read5.lua` for the graph, `src/gen5/gps.lua`): outdoors the graph's maps are the land matrix's 32 x 32
  blocks (`B<cx>_<cz>`), a zone with a matrix of its own is one (`Z<zone>`). A square's flags bit 1 is a wall, bit 2 water;
  heights stop nobody but a cliff's: from engine 0.4.35 a step of 20 or more is a wall (`Elevation.steep`, asked where the
  ground is that far apart: `rec.steep`; a way out is taken before). Zones in `ASKED` (curved streets, Pinwheel Forest's logs, Dragonspiral Tower) are built by asking
  `Field:step` square by square; a street's rails are laid out as rows under its grid (`def.rails`; `R.unit` / `R.square` /
  `R.world` go between them, the engine's and the map's). `R.hops`: a shore on a block's last row, crossed in one move.
  The story's gates are flags and variables read from the scripts (`G`, `STANDS`, `SQUARES`), Gear Station's train a ride.
  The graph is of a season: `R.stale()` -> made again. The arrow is placed by the engine's `field.Route.project`; on a
  curved street its way is the one on the picture (`deps.aim`), and answers are kept while nothing moves (the engine makes
  the camera again at each: 4.4 KB a frame, 0.1 now). Test `tests/gen5_gps_test.lua [black|white]`: every step, seam
  and route against the engine.
- **The map's objectives** (`src/gen5/objectives.lua`): each zone's script file searched for shapes, nothing followed --
  an item put in 0x8000, how many in 0x8001, then the shared script that hands it over (2800-2819); a list's number and
  the clerks' 10110; a Leader's class in a trainer battle. A key item's mark is the first lasting flag or story variable
  set after (`MARK` where that's shared, or the item is handed back). The story's variables (0x4080-0x40dc) only count
  up: a beat is one of them and the number it's done at. A zone's place is its own, its parent's, or through its doors.
  Test `tests/gen5_objectives_test.lua [black|white]` (`DUMP=1` prints every place's rows).
- Tests `tests/gen5_host_test.lua`, `tests/gen5_startpad_test.lua [black|white]`, `tests/gen5_title_test.lua [black|white]`, `tests/gen5_dialogue_test.lua [black|white]`, `tests/gen5_scenes_test.lua [black|white]`, `tests/gen5_battlepad_test.lua [black|white]`, `tests/gen5_battleui_test.lua [black|white]`, `tests/gen5_menus_test.lua [black|white]`, `tests/gen5_models_test.lua [black|white]` (every page of the Pokedex, and the engine's
  save check after each model's changes; `DEX=1` prints pages).

## The land between, on the DS games' maps (2026-12-31)

These games fill the squares between places with one block of trees over and over, so the map was mostly square carpets
of the same tree. `src/map3d/wilds.lua` makes a landmass there instead, for both generations; it only does sums (no
engine, no drawing), so `tests/wilds_test.lua` runs it over a made-up region. `make`'s arguments and answer are
described at its top.

- **What a square is** (`square(cx, cz)`): "real" is the game's and stays as it is; "part" is the game's with holes in it
  (`has` says where there's ground); "isle" is an island (no land grows round it); "wood" wants land; "clear" is sea on
  purpose (under Unova's bridges, Vermilion's bay); nil is anybody's.
- **The shape**: distances from the places' land, closed (so gaps between two routes fill and the outside is rounded),
  with noise on the edge. Small seas inside become lakes, a sea square with land on all four sides becomes land, and
  land that touches no place is dropped.
- **The heights** start at each place's own edge, read from its block's drawn triangles (`edges()`), and rise into hills
  inland, into mountains where the game has rock.
- **The trees** are single ones cut out of the game's own block of them, thick beside a route and thinning to clumps.
  Grass, sand and rock are the game's pictures too. In Unova they turn with the season, and the kind of tree goes by
  the nearest filler the game had there (`sort`), so the snowy ones stay in the north.
- **The same each time**: the seed is fixed; it's made in slices (`breathe`), about half a second with the rest, and held
  in chunks of 3 x 3 squares, drawn as meshes that cost the frame nothing.
- An edge block with water in it counts as shore, not land (`blue`: a picture's average colour).

## HeartGold and SoulSilver (2026-12-30)

Branch `gen4`. In beta, and called that wherever players read about it: the engine's DS support is unfinished and will
break under us; we follow it, or send it a PR. The DS games take only a mod of API 3 that names them (`"api": 3`,
`"gen4"` in `games`): "API 3" below.

- **What there is**: the PC's desktop, WoobPad, Settings, themes, languages, notifications and the apps (below). `FEATURES` in `src/ds/main.lua` is the list: the engine's options page keeps only those rows, and the Settings
  app asks `env.has(id)` for its sections and rows. A new feature adds its option there.
- **The host** (`H`, the same interface as `src/gb/host.lua`): states on `game.stack` (`dsCanvas`); while one's there
  `Game4:step` runs nothing else, and `render.hud` still draws over the whole window, both screens. `H.free` is
  `game:roaming()` with that stack empty. `game.save` is a function here: the player is `game.player`, the options
  `game.options` (so `gen = 3` to hint_keys, haptics and controls_screen, and a stand-in game for `ManagerState:setOption`).
- **The PC**: every Center's is script 2010 of the common bank, begun by `field/Events.begin` (wrapped once per
  process). The desktop takes its place. Everything on that script's menus has an app: Boxes (its four modes), Mail and
  the Hall of Fame are windows of ours, so are the Photo Album (`src/gen4/photos.lua`, `src/apps/photos.lua`) and the Ball
  Capsules (`src/gen4/capsules.lua`, `src/apps/capsules.lua`); both shown once there's a photo or a Seal, the game's own screens
  (`H.photos`, `H.capsules`) only where ours didn't load. `H.hold` with an `over()` test brings ours back. `H.gamePc` (the script itself,
  past the wrap) is only the way out when ours can't open.
- **The Photo Album**: a photo holds no picture, only its place, the time and who stood there. `Ph.paint` lends the game's
  field scene (`game.scene`) a world at that place, through the engine's own `PhotoAlbum.draw`, into a 512 x 384 canvas, and
  hands it back as it was even when that fails halfway (the graphics stack too). The window paints one small print a frame at
  most, once it stands still, onto one sheet of 256 x 192 places (they develop out of the dark, which hides the 10-40 ms a
  place's land takes to load), and the one looked at fifteen times a second. Driver scratchpad `hg_photos.lua` (`N` photos).
- **The Ball Capsules**: everything is the save's own at once (`BallCapsules.store / change / wear / swap`); a Seal in the hand
  is out of both the case and the capsule, so `W.close` puts it back. Places are kept in the game's pixels (dx, dy from the
  capsule's middle within `Cp.R`). The case turns pages rather than scrolling, so any drag picks up. Seal pictures are painted
  once onto a sheet of 40 px cells. Try It is the engine's `BallCapsules.show` painted by `battle.anim.Draw.sparkle`, handed a
  graphics table whose `pop` puts the scissor right (it draws straight after leaving its canvas: the burst was cut across the
  top). Driver scratchpad `hg_caps.lua`.
- **START**: the DS menu has eight fixed places, other rows going under OPTIONS. WoobPad takes the Pokégear's, by its
  id, and the Pokégear is an app on it (`FieldMenu.openGear` on the card used last; without a card it crashes). A
  ringing phone still answers from the button.
- **₽** is the cart font's own `$` (`H.sign`).
- **The apps**: `src/ds/apps.lua` puts every model on `env`; the windows are the shared ones. An item outside
  `src/gen4` is a string, `"I17"` (`Gd.key` / `Gd.num`): a plain number from shared code is Gen 3's and goes through
  `Port.item`. `mon.item` in a record stays the game's number. A species is its National number, one of its forms
  species + `Gd.FORM` x form (the Pokédex's pages). No Items app: the game has no PC storage for items.
- **Only `game4` modules**: the loader refuses a mod the other generations' (`src.import.gen5.Binary`, which the DS
  engine itself reads with): `src/gen4/dex.lua` has its own small reader. The test's `H.engine` refuses them too.
- **The Pokédex** (`src/gen4/dex.lua`): Johto's numbers `a/1/3/8`, heights / weights `a/2/1/4`, learnsets `a/0/3/3`,
  wild tables through `Wild.table`, trees through `Headbutt.table` (the best of the kinds: which a tree is depends on the
  Trainer ID). START's button is taken by its id `dex` in `H.startRows`, asked when it's chosen.
- **The Phone** (`src/gen4/phone.lua`): the engine's `Calls`, run up to a question at once, as the Pokégear runs it (side
  effects and all). `live.typed`: the window types it, answers with `live.choice` (two or three), and may hang up.
- **The Radio** (`src/gen4/radio.lua`): the engine's `Radio` with a stand-in for the Pokégear. Its dial is a disc, ours
  a band: `KNOBS` gives each station a place.
- **The 3D map**: `src/gen4/map3d.lua` is the model (the interface of `src/map3d/model.lua`), `src/gen4/map3d_land.lua` the
  drawing: these games' land is already 3D, so nothing is built from tiles. A region has `native` (the land: `prepare /
  ready / progress / good / problem / limit / release / draw`), and `src/map3d/render.lua` draws that after its sky and
  before its weather and frost; the flat map is the same meshes from above. The shared window does the rest.
  - The outdoor matrix (0) is 47 x 17 blocks of 32 x 32 tiles; one map unit is 16 tiles, so a block is 2 units. Johto is
    columns 0-29, Kanto 27-46. A mesh per block model and area, drawn wherever the matrix uses it; textures in three
    array images (32 px twice, 64 px); the light is the game's own table by the hour, the windows' night pictures too.
  - Squares the matrix leaves empty between lands, or fills with models 208 (woods), 209 (sea) and 210 (rock), are made
    by us: "The land between" above. The sea is drawn far past the edges. Rock walls stand where a block is higher than the one beside it.
  - **The models have no backs** (the game only looks north): `region.turn` holds the yaw (`scene.lua` `stepCamera`).
  - What's shown follows the save: `mapUnlock` 0 / 1 / 2 hides Kanto (`limit`), towns' visited flags are `0x9B0 + n`, and
    Johto and Kanto can't be flown between, as on the game's map.
  - The host wraps `FlyMap.new` (`H.takeMap`): Fly from the party menu and the Centers' wall map open ours; the answer
    goes back as the game's does. The Pokégear's own map card is left alone.
  - Its GPS is under "The GPS", its objectives under "The map's objectives". A mod can't use `ffi`: the meshes are filled with `setVertex`, in slices.
  - The engine at 0.4.23 crashes as any Fly takes off, with no mod on: `Game4:field` takes `Show.camera` (a zoom's record)
    for a doorway's `camera()` (`self.scene.passage`). Its own to fix; scratchpad `hg_rawfly.lua` shows it, and
    `hg_fly.lua` stands in for it to test ours.
- **Other mods' Pokemon, moves and items** (`game.data`'s DS records): `src/gen4/data.lua` asks the engine's `Species` /
  `ItemList` / `MoveList` for what was added; nothing stops at 493 or 536.
- **The party, the Bag and the summary** (`src/gen4/menus.lua`; options `menuParty`, `menuBag`, `menuSummary`): the shared
  window over the START menu, which stays in `game.menu`; `party.lua` and `bag.lua` are its rules.
  - `offscreen.lua` runs the game's own item, held-item, letter and form scripts with no picture (its Bag code over a
    stand-in, its party menu made and never shown) and hands their words, questions, HP bars, a level's numbers and the
    move to forget to our window. So what an item does, and to whom, is never decided by us.
  - A message about a Pokemon in bank 300 takes its name: `Os.about(id, i)`, never `Os.text(300, id)` (without the name
    it comes back empty and nothing is said).
  - A screen of the game's over ours (a letter, an evolution, naming): `H.cover` takes our state off the engine's stack,
    so that screen has the buttons, and puts it back after. `H.has` stays true meanwhile.
  - `Party.new` with prompt 29 (a script's "Choose a Pokemon.") and `ForgetMove.new` are wrapped, a stand-in returned.
  - More than five pockets: the tabs are pictures and the title the pocket's name (`bag_view.lua` `pictured`).
  - A battle's (`src/gen4/battle.lua`, `menuBattle`): the game's panel (`battle.panel`) stays, unseen, and is pressed as
    its buttons would be; `Mn.tick` puts our window over one that has come up. Words are bank 5 on its Bag's pages and 6 on
    its party's. Left to the game: link battles, the lesson, the Frontier beside a partner. `Bt.chance` is the engine's own.
  - Selling (`Mart.sell`): the Bag with `location = "shop"`, bank 10's words, paid through `env.mart`.
- **OPTIONS** (`src/gen4/options.lua`; option `menuOptions`): the engine's controller (`src.core.game4.Recomp.new`) is made
  and kept unseen; its rows are the window's, and `host.stack` is a stand-in, so a page a row pushes becomes ours (a group,
  CONTROLS over `BM.DS_BUTTONS`, a mod's options). Any other page (palettes, shaders) is lent the real controller as the
  START menu's `recomp`, with our state covered (`H.cover`) until it's put away (`Go.tick`). A row that needs the menu gone
  runs after ours has closed (`model.after`). `src.ui.OptionsMenu` isn't a mod's to load here: its type is the first
  page's. No MODS screen: the engine turns mods on and off in its launcher. Driver scratchpad `hg_opts.lua`.
- **The trainer card** (`src/gen4/trainercard.lua`; option `menuTrainerCard`): `TrainerCard.open` is wrapped (`Mn.wrap`) and
  answers nothing: the START menu stays under ours. Stars, records and dates are the engine's; the portrait and the Badges
  are drawn once from `a/0/4/9` and cut to their edges. `card.classic` (the window's button, START) opens the game's own
  after ours: signing stays there. Driver scratchpad `hg_card.lua` (`STARS=0..3`).
- **The real shops** (`src/gen4/realshop.lua`; option `realShops`): `Mart.new` is wrapped, the game's own counter made
  first and its `goods` asked for everything (stock, price, room, payment, the Premier Ball), so another mod's goods come
  along. Only a shop for money: the Pokéathlon's and the Seal shop have counters of their own. Buy only: selling is a
  separate answer to the clerk. The floors' looks go by the engine's own map names and the goods' pockets. Driver
  scratchpad `hg_shop.lua` (`MAP PX PZ PD`: which shop, where to stand).

Tests: `tests/gen4_host_test.lua` (stand-ins, no cart), `tests/gen4_models_test.lua`, `tests/gen4_menus_test.lua` and
`tests/gen4_map_test.lua` (the models, the menus played by their buttons and the map, over the real cart; skipped without
HeartGold). In the engine: scratchpad `hg_driver.lua` (one screen or two,
`DUAL`), `hgt_driver.lua` (by touch), `hg_menus.lua` (the party and the Bag) through `carno.sh`, over the engine's own `tests/gen4/support/goldenrod_save.lua`.

### More Boxes than the game's (2026-12-31)

WoobleDex's Bigger PC gives HeartGold / SoulSilver 42 Boxes and Black / White 40. A save keeps the game's own 18 or 24, so
the rest live in WoobleDex's part of the save and join the player's only between its `exports.boxes.open()` and `close()`.
`src/ds/more_boxes.lua` (`SC.more`, `X._test.moreBoxes`) asks for both:

- **Opened** through `Host.showing(app)`, which the shell calls before the PC, WoobPad or Boxes (`exports.boxes.pick`) come up.
- **Kept** while one of the game's screens is over ours (`Host.waiting()`: a Box renamed there would come back under its old
  name otherwise), **put away** by the host's tick once nothing of ours that shows Boxes is up.
- **Saving** meanwhile is WoobleDex's to put right: it takes them out for the writing and back in after.

`src/gen4/boxes.lua` and `src/gen5/boxes.lua` never keep a count: `Bx.BOXES` reads the engine's `Storage.boxes`, which
WoobleDex raises and lowers. A model with a smaller count would give a Pokemon in Box 24 a new place in Box 1. Addresses
and views are made the first time a box is asked for. A box past the game's own is named as the first one, with its own number.

### WoobleDex's power-ups on the DS games (2026-12-31)

`src/ds/power.lua` (Pw, `SC.power`, `X._test.power`) is the one place that talks to WoobleDex about Mega Evolution, Z-Moves,
Ultra Burst and Terastallization there: its `exports.powerButton` (what the Pokemon choosing can do, picking it, the moves'
new names, the cut-in) and `exports.battleHud` (what one has become). Nothing of the rules is ours. Types come back by our
views' numbers, 18 Fairy.

- **`Pw.hosting(fn)`** says when the button is ours (our battle UI or panel is up): WoobleDex then neither draws nor taps
  its own. It forgets that with the battle's session, so `Pw.read` says it again each time.
- **The battle UIs** (`src/gen4/battleui.lua`, `src/gen5/battleui.lua`) read it in the moves menu only (`readPower`), key 11
  `GIMMICK` and 12 `NEXT`; a picked one's moves come through `readMoves`' signature and stay while a move is aimed, when
  WoobleDex answers nil. `becomes` dresses the box (`mark`, `wear`, its types): asked five times a second, never every
  frame, as its answer on HeartGold makes 0.8 KB each time.
- **The panels** (`src/gen4/battlepad.lua`, `src/gen5/battlepad.lua`) have the same keys. A cut-in covers the window, so while
  `Pw.scene()` the panel draws itself again on top from a `render.hud` hook (`drawOver`, `watchScene`; let go `LIFT` after)
  and a tap skips it. On Black / White the battle's mode is WoobleDex's own `"wait"` meanwhile.
- **Drawn** by the views' `gimKey`. On the wide menu R's cap is under the words, or on the key's corner when a second key for L
  is below it. On the panel beside a triple battle's own keys the word is its first half (MEGA) when the whole would be too
  small to read.

**Galar Rising's Dynamax** comes the same way (2026-12-31). With WoobleDex it's one of `powerButton`'s kinds (`"dynamax"`:
`shown`, `toggle` and `cycle` as for the rest, `moveName` nil); without it, Galar Rising's own `exports.dynamaxButton`, asked
ten times a second (its answers make over a KB) with R done by us (`Pw.keyed` from the battle's `update`: whoever hosts that
button does its R). What that export doesn't say is read from its battle half (`_test.gen4Dmax`, each read guarded, as the
GBA games' `src/battle_gimmicks.lua` does): the Max Moves' names, a Gigantamax, its cut-in and skipping it.

**Under a cut-in** our boxes and words fade out and come back after (`Pw.clear()`), whoever draws last: the engine sorts a
hook's chain anew at every wrap with an unstable sort, so the panel's hook going on top could put our `render.hud` over
the cut-in's.

**The Pokedex** there asks WoobleDex for two things more (`env.wooble()`, its exports or nil): `formLabel(slot)` for the forms
that share a species' page (`Dx.forms`; by their ids without it), and `registerOwned(session)` as the window is made.

## The real shops

Every shop counter opens the Mart window full screen with that counter's model (`src/shop.lua`: the
Mart model's interface for one shop; selling stays the app's model's) in shop mode (`ctx.shop`: its
title and sign, its theme's colours, its clerk, buy-only shops without Sell, decorations' pictures).
The mod option `realShops`; with it off, or anything failing, the game's own screen.

- **Gen 3** (`src/realshop.lua`): `src.ui.game3.shop_menu`'s `show(opts)` wrapped once per process
  (`ShopMenu.__woobOs`); `opts.items` (the mart entry found by identity in `Marts._byKey`: its
  `martType` DECOR / DECOR2 is a decoration shop, Ruby / Sapphire / Emerald only), `opts.onClose()` once
  (the adapter's `finish` hides the money box and resumes the VM). Bought as the game's shop buys:
  Ruby / Sapphire / Emerald's Premier Ball (ten Poké Balls), `GAME_STAT_SHOPPED`, the Smart Shopper
  history told to the TV on the way out (`tryPutSmartShopperOnAir`), Slateport's PokéNews half price;
  decorations one at a time through `decoration_inventory.add`; FireRed / LeafGreen's quest log event.
  The clerk: the last talked-to object's own sprite (`VAR_LAST_TALKED`, `Objects.find`, `OwSprites`).
  Straight to the counter (`Rs.command`, a `script.command` wrap from main.lua): every clerk's script is
  `message` / `waitmessage` (maybe `checkflag` / `goto_if`) then `pokemart*`, then `loadword` + `callstd 4`
  ("Please come again") and `release` (all five games, 23-37 counters each). With the option on the greeting is
  skipped (a `pokemart*` within four rows of passing ops); the goodbye only when ours opened (`Rs.opened`, set in
  `Rs.open` during the synchronous `openShop`). Driver: scratchpad clerk_driver.lua (Oldale / Pewter).
  The Game Boy games' greetings are the shop screen's own, which ours replaces.
  Only a counter's own shop (2026-12-15): `Rs.command` counts the `pokemart*` it runs inside (`Rs.counter`), and the
  wrap takes a show only then (`w.counter()`); a shop another mod opens itself (Diamond Digging's fossil trader: the
  game's screen with a proxy session whose money is its spheres, settled in its `handleInput` wrap) is the game's.
  Other mods' goods: mods add them by wrapping `show` and passing a copy of `opts.items` on (Diamond Digging's
  Mining Tools, `lib/travel.lua`); those wraps sit under ours (ours is made at game.ready, theirs at load). So the
  wrap calls the chain below it with `Stack.push` stood in for and catches `ShopMenu._items / _session / _onClose`
  where the game's screen would be pushed (`Rs._catch`; the screen's fields in `KEEP` put back after), and opens
  ours on those; `opts.counterItems` keeps the script's own list for the mart entry (decoration shops), as a copy
  breaks the identity lookup. A chain that never pushes "shop" is another mod's own screen: left to it.
- **The fade** (both families): `Sh.openFull(..., { veil = true })` -> the host's own fade through black
  (`src/townmap.lua` `r.veil`: in = the field to black, up = the window from black, down, out = the field
  back; `Tm.VEIL` 0.45 s each, as the nurse's `FADE`; stepped in `Tm.draw`, buttons / fingers / the wheel
  wait while `Tm.veiling()`). The ctx's close goes through `Tm.leave(shut)`: the game's onClose comes once
  the field is back. The field shows through via the shell's `see` (the SEE layer flags; Game Boy
  `H.opaque`); `MapLayer.draw` paints the game's screen black only while it doesn't. `ctx.veilDelay`: the
  Mart's first words wait for it. Tests run it through at once (`unveil()`: the veil's `t` pushed back).
- **Game Boy** (`src/gb/realshop.lua`): the registry's `ShopMenu` (Gen 1: `new(game, stock, onQuit)`;
  ours pops itself, `onQuit` may be nil) and `Gen2MartMenu` (`opts.martType` STANDARD / BITTER /
  BARGAIN / PHARMACY, Crystal's rooftop as STANDARD; `opts.onClose` pops the screen on top: ours). The
  stock is the one the game's screen would show, after other mods' wraps (2026-12-15): Gen 2 runs
  `MartMenu.buildEntries` (as wrapped) on a bare `setmetatable({...}, MartMenu)` and takes its `entries` (an entry
  with no item of the game's keeps its own name and price); Gen 1's `ShopMenu.new` (as wrapped) is made off the
  stack and its BUY entry's `onSelect` run with `ListMenu.new` stood in for, which catches the rows and throws a
  sentinel to stop there (the mod sandbox has no `debug`, so the stock in its closure can't be read directly; the
  rows need the cart's ROM text, which gb_test lends). Anything amiss: `MartMenu.inventory` / `bargainRows` / the
  stock as handed over.
- **Key items** (both families): no shop of the games' sells one, a mod's may (Diamond Digging's Mining Tools, one
  at a time, and its `Bag.add` / `Bag.canAdd` wraps refuse a second): such a row is `one` (src/shop.lua: qty 1, sold
  out once bought; the window's stepper stops at 1) and starts sold out while the Bag has it. A named item on Ruby /
  Sapphire / Emerald (`MINING_TOOLS`) is drawn by the Bag's `drawItemIcon`, which such mods wrap (main.lua's
  `itemIcon`: a name isn't on the icon sheet). Driver: scratchpad `ddshop_driver.lua` in a separate game folder
  (`sb_dd`, `mk_sandbox.ps1`) with a copy of Diamond Digging whose manifest drops its Platinum import.
- **Looks** (`src/shop_themes.lua`): the counter's kind first (decorations, the bargain stall, herbs,
  the pharmacy, a rooftop), then its place (souvenir shops, the Indigo Plateau, department stores), a
  department store's floor by what its shelves mostly hold (balls, medicine, battle items, TMs, gifts),
  else the Mart's blue. The sign: the kind of shop, and the floor for department stores.
- **Stalls out in the open** (2026-11-17, from in-game shots of Slateport's market): a counter on a
  town's, a city's or a route's own outdoor map (`realshop.lua`: the map's id, its two-letter prefix off,
  `^..._CITY$` / `^..._TOWN$` / `^ROUTE%d+$`) is `where.outdoor`: the `stall` theme and kind (the sign
  "Market Stall"). The Mart window draws it with `env.stallView` (`src/apps/stall_view.lua`) in place of
  its shopfront: `backdrop` (the sky for the hour as the greeting reads it, the sun or the moon, clouds or
  stars, the sea's swell and glitter, gulls, the beach with its foam line) and `front` (the pale blue and
  white tent, its poles and shade, the vendor, a wooden table with a cloth, the stall's first goods on it,
  a cash box where the coins land); the stall is wider (`cw`). A standalone preview of every time of day:
  the scratchpad's `stallshot/`. In-game, Slateport's two decoration stalls opened no shop at all in the
  driver's runs (the engine runs `pokemartdecoration` only with the VM's `specialLayout` family "rse");
  the vitamin stall (the Energy Guru) opens ours; the TM stall's vendor isn't there in a new game.

## The title menu and the New Game screens

Option `titleMenu` (on; under Modern UI), every game; both stand aside for OmniUI (Gen 1 to 3, where it draws; not while
its `overlay` is off). Each is a state module
(`src/titlemenu.lua` Ti, `src/newgame.lua` Ng), a port per family that reads the game and presses its buttons
(`src/title_gen3.lua` / `src/gb/title.lua`, `src/newgame_gen3.lua` / `src/gb/newgame.lua`) and one view. The port's
shape is in each state module's header. Drawn from the shell's `render.hud` like the other panels; the pointer is theirs
while they're up.

- **Turned down stays off.** The look's notice (src/notice.lua) stores only the options it changes, so a no given while
  the option's default was off left nothing behind. `Ot.keepNo` (src/options_tree.lua), at game.ready, before the title is
  up, finds it -- "newLook-1" among `noticesSeen` without "titleMenu-1", and nothing stored -- and stores the no. The
  notice's answers put both marks.
- **Options at the title.** Gen 3 has no `game.save` until a save is loaded: a ManagerState made there is given
  `{ save = { options = game.options } }`, as the engine's MODS screen does, or what it sets is never written.
- **They decide nothing.** The game's list, speech, clock and names run untouched underneath: a press sets the game's own
  cursor and is handed on as that game's A or B. A failure (`state().failed`, logged) leaves the game's own screen for
  good; so does a screen over the speech that isn't known (another mod's).
- **The title's wraps:** Gen 3 `Boot.update` (`__woobOsTitle`), Gold / Silver / Crystal `MainMenu.update`, Red / Blue /
  Yellow the plain Menu `TitleState.openMenu` puts up, its rows known by the list the game hands to the mods' hook.
- **The card** reads the save from the disk on a copy; no session is touched.
- **The speech** (`port.read(R)`, each frame): who's on stage, what's printed so far and the whole of it (so the size
  doesn't change as it types), what's asked. The view has its own stage motion. Names are typed on `src/keyboard.lua`:
  the game's naming screen is wrapped only to be kept quiet, then told the name (`Naming.close`, `accept`, `confirm`);
  `kb.only` greys the letters a Game Boy game doesn't have.
- **Kanto Gear's keyboard** is the game's own naming screen shown on its screen, so the two are kept as one
  (`follow` / `agree` in newgame.lua, only while `deps.gear()`): `port.typed()` reads the game's letters, page, key and
  cursor, `port.type()` sets them, `Kb.put` / `Kb.key` are the same for ours. Whichever changed since they last agreed is
  followed by the other. On Gen 1 to 3 a touch there comes as the cursor put on a key and a button already let go
  (`tapped`, `port.taps`): SELECT is then the other case and START is OK. A key ours doesn't have is left to the game
  (`Ng.keys` returns true); Red / Blue / Yellow's two-letter tiles are refused. HeartGold / SoulSilver make a page's
  letters as it's drawn: `port.type` answers false until then and is asked again. An error stops the following, not the
  keyboard.
- **The room** is the safe area cut to the game's own part of the window (`vp.width`, `vp.height`): with Kanto Gear in
  the same window the rest is its. The START sheet, SAVE and the title menu do the same.
- **Red / Blue / Yellow's people** are four greys, painted in colours of our own by hand (`sheet` / `cutOut`): the
  game's palette shader carries its fade while a picture is coming on.
- **HeartGold / SoulSilver** (`src/gen4/title.lua`): `Title.update` / `Title.action` stood in for once a process
  (`Title.__woobOsTitle`). Keys come one at a time there: each is kept for the page's step while it's up, and what the page
  chose is tapped, let through to the game's own action with its beep off. The page has asked about the save, so the
  game's own question (mode "replace") is answered in the same key. Row "slot" is only this family's; after it the port
  says "wait" for a moment and the page reads the other save. Mode "refused" and no save: the game's own.
  The New Game screens (`src/gen4/newgame.lua`) read `game.title.intro` (Intro.lua): the topics and "understood?" with
  the title's own Pokémon alone on the stage (`alone`, `title`, menu "topics"), a topic's paragraphs as a page's rows,
  Back = START (`port.backKey`), the people cut from their whole screens (`PEOPLE`), names over `Naming.action`. Both
  screens shown: the game's own. The cart's words stay the cart's; Boy / Girl are ours (it has pictures only).
- **The logo** (`src/titlelogo.lua`): a port's `logo()` lends the pieces of its game's title picture (read from the
  player's cart, never kept in the mod: `{ parts, flat }`), painted on one canvas, its plain sky taken out when `flat`,
  cut to what's drawn and refused when nothing clear is left. Then the name in words stands in, as on Red / Blue /
  Yellow, which have none. Drawn by the `LOGO` shader: whole dots with soft edges at any size. Let go with the menu.
- **The page** is one layout for every wide window: the logo over the card at the top left, the legend whole on top of
  the buttons at the right. Upright: the legend stands on the card, the logo over it or beside it. All of it is placed
  by the picture's drawn pixels (`env.dexSprite.measure`), so nothing overlaps whichever mod's picture it is
  (`within`, `arrange`); the test goes over eight window shapes. The Game Boy games ask WoobleSpritePack for the
  legend first, then the cart.
- Tests `tests/title_test.lua`, `tests/title_gb_test.lua`, `tests/gen4_title_test.lua`,
  `tests/gen4_newgame_test.lua`. In the engine, Gen 2 needs `POKEPORT_BOOT_CINEMA=1` to boot
  through its title under a driver.

## The touch START menu

Option `touchStart` (off; under Modern UI), Gen 3. `src/startpad.lua` (Sp, `X._test.startPad`) wraps the engine's
`start_menu` functions once per process (`StartMenu.__woobOsStart = { own, impl }`): `draw` draws nothing while ours is
up (the game's again within half a second should ours stop being drawn; for good after an error), `move` / `confirm` /
`cancel` / `update` take the buttons.

A Pokémon's condition is a tag over its HP bar (`P.tag` in startpad_view.lua, the save page's too): `deps.status(mon)` gives
the id and word the party menu uses; none for an egg or a fainted one.

- **It decides nothing:** a key sets `StartMenu.cursor` and calls the game's own `confirm`, in the game's step (`todo`,
  carried out from `update`), never from the touch. So link rooms, the Safari Zone, the Pyramid, SAVE and every mod's
  `onSelect` are as they were. Emerald's PokéNav lesson (`_tutorial`: its script waits on a row by its place) and
  OmniUI's overlay keep the game's menu.
- **One cursor:** `follow` keeps the ring and the game's cursor on the same row, whichever moved. Kanto Gear shows the
  game's list, and a row touched there is its cursor put on it and A. HeartGold / SoulSilver do it between `SM.cursor` and
  the field menu's `cursor` too (`pair`), and SAVE's No is the game's `prompt.no`; the game draws its own menu for the
  Gear's screen (`on.draw`, while `g.dualScreen` is lent).
- **The rows** are `StartMenu.ENTRIES` after `ui.start_menu.items`, so another mod's is there whenever it was added.
  POKéMON, SAVE and an EXIT that only closes (Ruby / Sapphire) have places of their own; an EXIT that asks to leave
  (`exitConfirms`) is the TITLE SCREEN key. `STYLE` has the known ids' colours and pictures; any other row gets a
  stand-in (the cube, a colour of `OTHER` by its key). **For other mods:** a row may carry `glyph` (a name from
  `exports.apps.icons()`) and `color` (`{ r, g, b }`, 0..255) and is drawn with those. Rows without an id are fine (the
  achievements mod's TROPHIES has only its words; `SUITS` gives a few such rows a picture): a tap runs the row's own
  `onSelect` in the game's menu, the touch pad comes back for whatever it opens, and START is there again after.
- **The order:** Settings `startOrder`, ids joined by commas (a row without an id: `=` and its words). `arrange` puts a
  row it doesn't name after the one it follows in the game's list; `keep` leaves rows not here now where they were.
- **The drawing** (`src/apps/startpad_view.lua`): a second instance of the battle panel's view lends its buttons,
  lettering and ground (`V.begin / button / word / ground`); `kind = "glyph"` is an app's picture, its holes let
  through. A sheet over the foot of an upright window, a panel at the right of a wide one (`P.layout`); three rows of
  three, then it scrolls: the next row peeks out (`PEEK`; the rows `P.grid()` says fit aren't a whole number then), an
  arrow key over it (`LESS` / `MORE`, a row a tap), a bar in the margin. The rows follow the finger and settle on one.
  Its edge over the field is a raised rim with a grip (`rim`), so it reads as a drawer.
- **Put away by a swipe** (right on a wide screen, down on an upright one): the way a drag goes is settled as it sets
  off (`p.axis`), so rows dragged back down with the finger drifting sideways stay rows.
- **The shell** draws it as it does the battle panel (the touch pad off meanwhile) and gives it every touch.
- **SAVE** (`src/savepad.lua` Sv, `X._test.savePad`; its page `src/apps/savepad_view.lua`, drawn by `P.draw` for scene
  "save"): the engine's `save_menu` wrapped the same way (`SaveMenu.__woobOsSave`), whoever opened it (START, a link
  room, the Frontier). The game asks, writes and goes on; the page follows `SaveMenu._phase`. FireRed / LeafGreen write
  inside the overwrite question's Yes: that press is held (`writing`) until "Saving" has been drawn (`DRAWN` frames,
  `WAIT` at most), then passed on; Ruby / Sapphire / Emerald's `saving_msg` waits for the same. A write that takes long
  doesn't bring the game's box back (`shownAt` set after it). The answers are where SAVE and CLOSE were. Tests
  `tests/savepad_test.lua [game]` (`saveGame` stood in for: nothing written).
- **HeartGold / SoulSilver** (`src/gen4/startpad.lua` Fm, `X._test.fieldMenu`): `Fm.engine(name)` answers the names
  startpad.lua and savepad.lua ask the engine for with stand-ins of the same shape (`SM`, `SV`, a stack whose top is "start"
  or "save") over the engine's `FieldMenu`, whose `new / action / update / draw` are wrapped once per process
  (`FieldMenu.__woobOsStart`). A row sets the menu's cursor and presses "z" in it. `menu.overField` is the engine's own
  flag for "draw the field under this". Rows of ours: the Running Shoes, the registered items, `menu.extra` (what other
  mods add: the game lists those under OPTIONS). The save's page follows the words the game's script asks for by number
  (`PHASE`, bank 40); an answer waits for its question and counts once (`sent`). `deps.note`: who's ringing, the
  contest's or the Safari Zone's Balls. Both screens shown: the game's own. Test `tests/gen4_startpad_test.lua`; drivers
  scratchpad `hg_start.lua`, `hg_start2.lua`.
- **On a second screen of the player's own** (HeartGold / SoulSilver, Black / White): "The second screen" below.
- **Checks:** `tests/startpad_test.lua [game]`; in the game, scratchpad `start_driver.lua` (NaviPlay as the third
  party; `PADCHECK=1` with `POKEPORT_TOUCH=1` for the touch pad -- NaviPlay hides the pad itself while its panel shows).

### The second screen (the option `secondScreen`, "Lower Screen", on by default)

HeartGold / SoulSilver and Black / White on a handheld with a second display of its own. The engine finds that display by itself
(`src/core/ds/Companion.lua`), sends it the game's lower screen and gives touches back; the window has the upper one alone.
`src/ds/lower.lua` (Lw, `X._test.lower`) puts pages of ours in that picture's place.

- **When** (`Lw.on`): the option, `Companion.apart()` (the display has taken a picture) and `H.both(g)`. The engine closes
  the display by itself when a mod wraps `render.compose / letterbox / output / zones`, as Kanto Gear does, so neither is
  asked for by name. Both screens in one window (a phone, a computer) are the game's own.
- **The picture**: `Companion.draw / update` are wrapped once per process (`Companion.__woobOsLower`, put to rest at
  `session.ending`). The engine makes its canvas on the first draw at 512 x 384; `love.graphics.newCanvas` is stood in for
  during that call alone, so it's 768 x 576 (`Lw.W`, `Lw.H`) and words are sharp. The engine keeps it: the game's own picture
  is scaled to it whenever no page of ours is up, the option turned off included.
- **How often**: the engine reads the canvas back for every picture it sends. A page is drawn 12 times a second while still
  (`SLOW`), 30 while it says `busy()` or the game fades, and at once when its `mark()` changes; a draw left out sends nothing.
- **A page** (`deps.pages`, the first whose `up()` is true): `{ id, up, draw(G, vp, t), busy, mark, pointer, tick, fades }`.
  `vp.whole`: all of the picture is the page's, no safe area. One that returns false leaves the game's picture for that
  frame; one that throws leaves it for good, logged once.
- **Touches** come through the shell's `input.pointer` with the id `Lw.ID` ("companion"). The event's place is the one the
  lower screen would have in the window, which a mod can't work out on Black / White (the engine's `Preferences` is a Gen 4
  module, refused there): the place on the picture is noted from `SecondScreen.pollTouch`, stood in for during
  `Companion.update` alone. While a window or a scene of ours is up on the other screen touches are swallowed.
- **START on HeartGold / SoulSilver** is there whether the game's menu is open or not. Not open (`SM.idle`), `src/gen4/startpad.lua` reads
  `game.lowerMenu`, and a key is a tap on the game's lower screen where that button is (`FieldMenu.touchLower`): what may be
  pressed when, and a step finished first, is the game's. Another mod's entry has no button there and waits for the step
  itself (`later`). CLOSE is the A button then, with the game's word for it (`SM.word`). While somebody speaks the keys are
  dimmed but that one (`SM.dim` "keys") and every tap is the game's, which reads on. `Fm.what()` is nil, and the game's own
  lower screen shown, in battles, contests, the Safari Zone, the Union Room, for questions and lists, and with the Dowsing
  Machine. It doesn't ask for `touchStart`.
- **START on Black / White** (`src/gen5/startpad.lua`, `deps.low`) is there while the game's menu is open; closed, that screen
  is the game's (the C-Gear, or the panel it has before that), whose own tap opens the menu. `at()`'s fourth value: only to be
  seen, as it fades into a page (`g.cover.view == "menu"`) or waits under a window of ours (`SM.dim` "all"), no button or tap
  heard. Closed, the game's menu would slide off that screen for three frames: `menu.closeAt` is held back while it's drawn
  (`on.look`). The ring only when a button opened it (`fingered()`: the engine lends the game a mouse while a finger is down
  there). Coming back from a page its keys don't rise again (`Sp.onShow`, shown within `FRESH`).
- **The fades** are the game's (`fades = true` on a page): `H.fading(g)`, `H.drawFade(G, g)` over 256 x 192, drawn over ours.
- **The keyboard** (`src/ds/namepad.lua` Np, `X._test.namePad`) is the same page over a board per family, which is the game's
  naming screen (`Nb.screen() -> screen, id, leaving`): `src/gen4/nameboard.lua` (`game.namingScreen`, shared with the New Game
  screens) and `src/gen5/nameboard.lua` (`g.naming`, one object for every name: `pages`, made anew for each, is its id). Letters
  are written into the game's own screen as they're typed, and OK is that screen's OK pressed. The buttons: `Naming.action`
  (Gen 4) or `Game5.press` (Gen 5) wrapped, `__woobOsNamePad` on each.
- **Checks**: `tests/gen4_lower_test.lua [heartgold|soulsilver]` and `tests/gen5_lower_test.lua [black|white]`, over the engine's
  own Companion with a stand-in display. In the game: scratchpad `lw_run.sh <game> <tag> <w> <h>` with `DUAL=false` and `DRV=lw_drive.lua | lw2_drive.lua | lw3_drive.lua`
  (`PART=`); `lw_lib.lua` stands in for the display, `REAL=1` opens the engine's second window; Black / White: `bw_all.sh <game> <tag> "<mod ids>"` with `DRV=bw_low.lua | bw_more.lua |
  bw_who.lua`. Not seen on a real handheld.

## The modern menus

### The Game Boy games' menus

`src/gb/menus.lua` (Mn: the takeover), `src/gb/party.lua` (Pt, src/party.lua's interface) and `src/gb/bag.lua` (Bg,
src/bag_rules.lua's), under the same windows. The screens come through `mod.content.screens`: Gen 1 `PartyMenu` /
`SummaryMenu` / `BagMenu`, Gen 2 `Gen2PartyMenu` / `Gen2SummaryMenu` / `Gen2PackMenu` (the mart's and item PC's packs,
built with `world = {}` and held by those screens, stay the game's). A carrier stands in the game's screen's place and
opens the window over it; `H.forward(MAP_ID, carrier, onGamePop)` makes our host state answer the methods the game
calls on "its" top screen (Gen 2's `list:refuse`, `stack:top():showItemResult`) and a pop by the game closes ours and
takes the carrier with it (host states' `exit`, `closing` set by `H.pop`). Gen 1's party callers hold the menu object
(`onSwitch(mon, menu)`: `refuse` / `close` / `animateTo` / `setMessage`). While a window is up, the game's own pieces
come into it: its party list asked for by its item code opens as a page over ours (`W.innerParty` / `W.innerDone` in
src/apps/menus.lua; an inner carrier with `woobOsAbove`, forwarding the buttons, which `Sh.frame` treats as
see-through) and `src.render.TextBox.new` (wrapped once per process, `__woobOsMenus`) gives a `woobOsAbove` stand-in
whose text is our words box (`W.say`, or `W.ask` for `opts.choice`). The Bag's USE is the game's own bag built off the
stack: Gen 1 `BagMenu.new` with `list.index` on the row, `list.onChoose`, and in the field its USE box's first entry;
`list.close` closes ours. Gen 2 `PackMenu.new`, `pocketIndex` + `rebuild()` + `index`, `showMessage` ours,
`useSelected()`. Field moves: Gen 1 the overworld's own calls (refusals in our box, the move after ours closes), Gen 2
`World:useFieldMove` with `showText` caught, then the party menu's own exits. Held items through Gen 2's
`HeldItemMenu` built off the stack (`say` / `ask` / `close` ours). Matchups: Gen 1 `TypeChart.effectiveness`, Gen 2
`Damage.typeMultiplier` (tenths). Catch chance: the battle's own `catchChance` (a percent), wild only.

Kanto Contests (`kanto_contests`, another author's mod: Gen 3-style contests on these games) puts a contest page on
the game's Gold / Silver / Crystal summary only; ours shows the chosen move's contest side from its public exports
(`src/gb/boxes.lua` `contestOf`, `deps.find` = `mod.find`, looked up once): `categories[id]` ("COOL" ...) gives the
category chip alone (the summary leaves out the hearts and words when `appeal` is nil). Its appeal, jam and effect
words aren't exported (a local table); a `contestMove(id) -> { cat, appeal, jam, text }` export (Gen 3's points, tens
a heart, as its own table) is read when it's there. `Bx.contestSource(exports)` is gb_test's seam.

WoobleDex gives the Game Boy games natures (from the DVs), abilities, and on Red gender, a held item and a Sp. Def, and
draws them on the game's own summary (its `src/gen12/summary.lua`). Ours reads its public `exports.traitsOf(mon, data)`
(WoobleDex after 1.20.3: `{ nature, natureName, raises, lowers, ability, abilityName, abilityText, gender, item, spDef }`,
item and Sp. Def on Red only); before that, the same record made from its internal `exports._mech.core` as its page read
it (`traits.nature / mods / gender / spDef`, `abilityForMon(record, dvs)`, `abilityName`, `facts.genderRates`; Red's
item in `mon.extra.national_dex_gen3.item`; no ability words). `src/gb/boxes.lua` `dexSource` / `dexTraits`, looked for
until found (both are built while WoobleDex loads). The nature is an Info row with what it raises and lowers and the stat
rows' marks; the ability the Info card's line with its words; on Red with WoobleDex the stats are `ROWS1X` (Special as
Sp. Atk, its Sp. Def beside it). Drop the `_mech` route once players have the WoobleDex with `traitsOf`.
`Bx.traitSource(fn | core | false | nil)` is gb_test's seam (a traitsOf-like function, or a core for the older route);
driver scratchpad `gbsum_driver.lua` (`mods_run.sh red <tag> gbsum_driver.lua woob_os national_dex_gen3`).

Hidden abilities (2026-12-08): WoobleDex's Ability Patch and Battle Bond (released 2026-12-09) keep the flag on the
Pokémon (`mon.extra.national_dex_gen3.hiddenAbility`, and on Gen 3 the ability itself in `mon.ability`, which our reads
already take first); its `exports.abilities.hasHidden(mon)` (both families) is what we ask. Gen 3: main.lua
`env.bx.hiddenAbility` -> `Bx.info`'s `hidden` (the Boxes preview) and `Bx.summary`'s `abilityHidden`; the party's
`deps.hidden` -> `card.abilityHidden`. Game Boy: `src/gb/boxes.lua` `Bx.hiddenAbility` (the summary) and `Bx.traits`
(= `dexTraits`), which the party's card reads through `deps.traits` / `deps.hidden` for the lead's ability and nature
(it showed neither before); `fromCore` hands the Pokémon to `abilityForMon` so the older route sees a patch too. Drawn
as `K.typeBadge(T("sum.hidden"), C.hidden, ...)` (a violet pill; headless, with no atlas, the summary writes the word
and the others leave it out). Kept per Pokémon like the rest of the summary: a patch shows on the next build
(`Bx.forget`). Tests: menus_test (Gen 3), gb_test.

A move to forget: Gen 1's `MoveLearnMenu` is the game's own (its questions, words, finish) with `askForget` replaced on
the instance -- our summary's forget page in the window that's up (`W.forgetFor`, a `woobOsAbove` stand-in pushed over
it meanwhile), else its own full-screen summary; Gen 2's field list (`Gen2MoveDeleter` layout "forget", the move from a
once-per-process wrap of `Game2.learnMoveOn`) a carrier or, with a window up, a stand-in; Gen 2's battle through a wrap
of `BattleState.answerForgetPrompt` (its `pendingLearn.move` is the entry, `{ id, pp }`: the summary shows its id),
answered with `battle:resolveForget` as its own list's A. Crystal's Move Tutor ("Gen2MoveTutor"): the game's tutor built
off the stack is `m.tutor`; the party in its move-tutor mode (`Pt.tutorTag` / `tutorMove` / `tutor` on it); its
`finish` pops "its" screen. Red / Blue / Yellow's scripts that build their own party list (the Day Care, the Name
Rater, the Fan Club, the Union Room board): `PartyMenu.new` wrapped once per process (`__woobOsNew`) for `pickOnly`
callers. Mail: Gen 2's `MailMenu` built off the stack like `HeldItemMenu` (its `text`: the World's, else `gen2Text`).
The Bag: SELECT moves one stack within its pocket (`Bag.stackRows` over `Bag.order` and `save.bagStacks`, the rows
reordered, written back by `Bag.setRows`, so a split stack's count goes with it); SEL is `World:registerItem`.

A move chosen for something: Gen 1's `MoveSelectMenu` (an Ether's, a PP Up's: `Screens.push(game, "MoveSelectMenu",
mon, prompt, onChoose, onCancel, picker)`) and Gen 2's `Gen2MoveDeleter` outside the "forget" layout (a PP item's in
the field and in battle, Blackthorn's Move Deleter through `World:chooseMoveToDelete`) are a state of ours
(`woobOsPick`, `woobOsAbove`) opening the summary in its choose mode (`S.choose`: the question's word key; no fifth
row, HMs allowed, A picks, B none): `W.pickFor` in the window that's up, else full screen. Gen 1's answer is
`onChoose(slot, menu)` with the menu `held` until the game's words are read: its picker's `close` takes a held menu
it owns (the game's `PartyMenu:close` does; our inner carrier's `close` too), "PP is maxed" calls `menu:ask()` (ours
asks again). Gen 2's callers pop the list themselves. The question: the item our Bag is using (`usingItem`, set by
`Bg.useHandler`; Gen 2 also by wraps of `Game2.usePartyItem` / `BattleState.pickMoveForItem`, since its field USE
closes our Bag before the list), PP Up's own; the Move Deleter's from a wrap of `World.chooseMoveToDelete`
(`__woobOsDelete`).

OmniUI (another author's mod) dresses and drives a state by its `screenId`, and takes an `isMenu` one for a small menu
over whatever it knows underneath, which it then draws over ours; a state it doesn't know, it leaves alone. So every
Game Boy carrier refuses the registry's `screenId` stamp (`H.noId`: the PC's, the Pokédex's, the Pokégear's, the
shops', OPTIONS', the scenes', the menus'), and no state of ours on the Game Boy stack has `isMenu` (the engine reads it
only for the game's speed). Tests: tests/gb_test.lua's menus and Bag blocks; driver scratchpad `gbmenu_driver.lua`.

The options: `modernMenus`, then one per category, each `visible_if` modernMenus (`pokedex`, `menuBag`,
`menuParty`, `menuSummary`, `menuBattle`, then `gearMenus`). src/menus.lua's gates ask `on(kind, battle)`
(`Mn.allowed`): main.lua's `deps.on` is Modern Menus, then the category's key (`MENU_OPTION`), then
`menuBattle` for one in a battle (the summary's battle from `Mn.inBattle()`, the party's from its mode, the
Bag's / the Pyramid's from `opts.battle` / its location). The Pokédex's `env.dexOption` (and src/gb/main.lua's
`dexOn`) needs `modernMenus` too, on every game. A page opened inside an open modern menu (the Bag's USE on
the party, the party's GIVE from the Bag) stays ours whatever its own switch says.

The game's own Summary, Party menu and Bag replaced on FireRed / LeafGreen / Ruby / Sapphire / Emerald by
our own, in phases (the plan: the Summary, then the Party, then the Bag); the mod option `modernMenus`.

- **The update's notice** (`src/notice.lua` No, `env.notice`; the page `src/apps/notice.lua`, app "notice", never on the
  grid; every game): `No.NOTICES` (each an `id`, `was` the one it takes the place of, its `features`, its words' keys).
  Every main's `frame` calls `No.step(game)` (cheap: done once answered or none pending); free in the field `No.WAIT`
  (1.5 s) -> the newest unseen opens through `Sh.openFull("notice", ..., { fade, chrome = false, notice })`
  (`ctx.notice`; the window asks `ctx.seeField(true)` on its first draw). Now `newLook-1`: a row with a switch for each
  option of the look this game has (`deps.has`; the touch ones where it's played by touch alone), all on to begin with,
  the chosen one shown by `src/apps/look_previews.lua` (drawn live from the kit: the player's theme, language and party,
  the title's own backdrop through `env.titleBack`; no cart pictures shipped; going round by itself while the keys have
  the focus). Install -> `No.answer(n, picks)`: only what differs is set, as the mod list's own screen does
  (`src.mods.ManagerState.new(game):setOption(modId, key, value)`: `loader.modOptions`, the save's options,
  `game:writeOptions()`, `mod.options_changed`); with all of it on, the options only other games have too. Not now
  (`picks` nil) changes nothing, except that whoever never answered `modernMenus-1` keeps the game's own menus. The id goes
  into Settings `noticesSeen` (comma-separated, the installation's) first. Everything's set before the install page
  starts (the theme too: its row, first, wears each on the page itself through `No.try` -- the kit's theme and `Tf.try`'s
  face, nothing saved, `applyTextSize` standing off while `No.trial` -- and the answer sets the mod option and Settings'
  `theme`), so that page (`INST`'s times) is only shown: any press goes past it, and it closes from `W.input`, never in its
  own draw. All of it on already (`No.asks` false): the note alone. The strip asks not to run other UI mods with WoobOS,
  in red while `env.omniOn()`; no mod is named (the owner). On the DS games the options are set through `deps.set`
  (`env.setOption`: their game's own table doesn't hold them) and a preview's Pokémon is read by `env.spOf`. A later update's notice: a new entry (new id) and its words.
  Tests: `tests/menus_test.lua` (the end), `tests/ds_notice_test.lua`; driver scratchpad `nl_driver.lua` through `tt.sh` (`OFFONE=1`, `BYTOUCH=1`,
  `LANGC`).
- **The welcome** (`r.hello`, made in `D.open` by `hello(ctx)`: `boot.welcome` with the player's name): from `D.BOOT.HELLO`
  on, in the bar's place, and whole on the way out of a skip. WoobPad has numbers of its own and no bar, only on the
  first `ctx.rise` for a session (`greeted`), never on an app or back from a game screen, nor where `SLIDE.IN` is 0 (the
  tests). Boot Screen off: neither.
- **The boot's look** (`src/boot_look.lua` Bo, `env.boot`, the desktop's `deps.bootLook`): the PC's boot (`D.BOOT`'s times)
  and the notice's install page. The W written stroke by stroke in its path's order, a light along it, both through a
  canvas so it fades as one; `env.titleLook()`'s key colour. Without it the desktop draws the plain W. Driver scratchpad
  `boot_driver.lua`.
- **The title menu's corner**: `mark` (titlemenu_view.lua) writes "WoobOS v" and `env.version`, the manifest's. On the
  title menu alone, not the New Game screens after it (the owner).
- **OPTIONS > WOOBOS** (`src/options_row.lua`, installed at the top of main.lua so every game has it): the engine's
  `ui.options.rows` hook (`next()` first, ours on the end: it lands with the other mods' rows after MODS), its
  value "N OPTIONS" counted once from `loader.optionSchemas`. Chosen: Gen 3 `src.ui.game3.mod_manager.show` (the
  manager in `._mgr`), the Game Boy games `src.ui.Screens.push(game, "ManagerState")`; then `openOptions(byId[
  modId])` and `backStack = {}`, so B leaves the manager for OPTIONS. Drivers: scratchpad `optrow_driver.lua`
  (Gen 3), `optrowgb_driver.lua` (Game Boy).

- **The takeover** (`src/menus.lua`, Mn): `src.ui.game3.summary_menu`'s `openMenu` wrapped once per process
  (`SummaryMenu.__woobOs = { orig, impl }`). Ours for the party menu's SUMMARY (field and battle: no
  `context`) and every `mode = "select_move"` caller (battle level up `Ui.askForget`, the party menu's TM /
  Rare Candy / Move Tutor, the evolution scene, the Move Relearner, the Move Deleter with `forgetMove`); the
  game's for `context` "box" / "factory" / "party" (Ruby / Sapphire's Day Care) and trades (`mode
  "trade"`, `enemyParty`, `owner`). Opens `Sh.openFull("menus", ..., { menu, chrome = false })`; answers as the
  game's: `SummaryMenu._cursor`, `onClose(cursor)`, then `onSelectMove(slot 0..3 | nil)`.
- **In battle** the game doesn't route input through the UI stack: it asks `SummaryMenu.isOpen()` and calls
  `update / handleInput / draw` itself (`battle/init.lua` `party_menu_input`, the level up's learning). While
  ours is open those wrappers answer for it: `isOpen` true, `handleInput` to the host through `Sh.feedHost`
  (the host takes input once a frame: the field's layer and the battle's call in one frame, the first only),
  `update` / `draw` nothing, `close` ours as B (a battle's end).
- **The shell**: `ctx.menu` passed to the window; a layer taken away by the game (a reset, a quick-load) closes any
  `Sh.openFull` screen (`ctx.full`: the modern menus, the Pokémon Center, the shops, the trainer card) as B
  (`opts.cancel`, then its own close: the Pokémon Center's held script let go), so the caller hears back; `Tm.close`
  then runs a veil's waiting `after` as well as the shrink's; a full-screen app window without a toolbar sits above its hints.
- **The window** (`src/apps/menus.lua`): the summary's state and input are `src/apps/summary_ctl.lua`'s (also
  the Boxes' now: `Ctl.open / show / input / tap / hints`, `S.picked` the answer), drawn by
  `src/apps/boxes_summary.lua` (`S.back` the top's word; `S.learn` a fifth row marked New, the question above,
  `S.hm` the refusal; the kit's motion). `Bx.moveRecord(id, T, slot, pp, maxPp)` makes any move's row (the
  move to learn), `Bx.isHm(id)`.
- **Tests**: `tests/menus_test.lua` (all five games; Ruby / Sapphire's own summary has no art headless, so
  there only that ours declines). In-game: the scratchpad's `menus_driver.lua` (the party menu's SUMMARY,
  a wild battle's POKéMON → SUMMARY via `BattleBridge.startWild`, `Ui.askForget`; A through the battle's
  opening words; the first input after opening is the host's wait for the opening A to be let go).

### The OPTIONS screen (`menuOptions`)

**Controls** (2026-12-11): OPTIONS > Controls was still the game's own rebinding screen over ours. It's a page of
the window now, `src/controls_screen.lua` (Ct, `env.controlsScreen`), over the engine's own `src/ui/BindingsMenu.lua`
made off the stack and never drawn or updated: `bm:beginCapture(item)` (arms the engine's Input capture),
`bm:drainCapture()` once a frame while it waits (`page.tick`), `bm:clearBinding(item)`, `bm:commitBindings()` as the
page is left (`page.leave`: the live map changes only then, as on the game's screen -- a new A mid-screen would
turn the next confirm into a cancel). Reset all is ours (`options.bindings = nil`, written): the engine's pushes a
YES / NO box on the game's stack. What a button is on is read from `options.bindings[id]` as the engine reads it
(a key's name, `{ key, pad }`, `false` for an action left off), named roomier than its five letters (`KEYS` /
`PADS`). Gen 3 hands the engine's menu a stand-in game with `save.options` = the engine options, as its own
`controls_menu` does; the Game Boy games the game itself. Ways in: Gen 3 `controls_menu.show` wrapped
(`__woobOsControls`), Game Boy the "BindingsMenu" screen registered (a state that only pops itself); both only
while an OPTIONS window of ours is up (`Ct.inWindow`, set by the window as `Os.inWindow` is), else the game's own.
The window's part, generic: a page may have `tick()`, `busy()` (non-nil: a sheet over a dim, no button answers --
key presses still reach the game's buttons while a capture is armed -- nor the frame after), `cancel()`,
`start(ui)` (START; else START is back), `leave()`; a row `kind = "bind"` with `binds()` -> key, pad, changed
(two chips and a cross, `A.CLR + i`), `capture()`, `select()` (SELECT). Tests: optscreen_test (set, swap, a second
press, a tap, SELECT, START, the hand-over), gb_test. Driver: scratchpad `ctl_driver.lua` (presses put into
`Input.captureEvents`). The touch layout editor (Gen 2's) is still the game's.

The Game Boy games' are `src/gb/options.lua` (Go): `OptionsMenu` / `Gen2OptionsMenu` registered through
`mod.content.screens`, a carrier in the game's screen's place that opens the window (`Sh.openFull("options")`) and
answers as the game's does (Gen 1 pops itself then `onCancel`; Gen 2 calls `onDone(options)`, its caller pops). The
rows are the game's screen built off the stack (`M.new`), once with `Runtime.call` answering `ui.options.rows` with
its vanilla rows to tell the mods' apart; grouped by the copied `GROUPS1` / `GROUPS2` and `ORDER1` / `ORDER2`. Gen 1
rows run as they are (`value(game)`, `step(game, dir)`, `activate(game)`), Gen 2 ones through the instance's
`cycle(row, dir)` and its value column's rules; `model.ctx` is the game, `model.game` for a mod's page. A row that
pushes one of the game's screens over ours: `Sh.frame` leaves the menu undrawn while `H.isTop(id)` is false. The
mod manager's pages: `Os.wrap` on `ManagerState.openOptions`, the scene host on the Game Boy stack (`Sh.openScene`
works there since `H.isTop`). Tests: tests/gb_test.lua's OPTIONS block.

- **The model** (`src/options_screen.lua` Os, `env.optionsScreen`): wraps `src.ui.game3.option_menu.show` (FireRed /
  LeafGreen), `rse.option_menu.show` (Emerald) and `rs.option_menu.show` (Ruby / Sapphire) -- an in-game OPTIONS only
  (`opts.session`; the title screen's stays the game's) -- with `Sh.openFull("options", ..., { menu, noHints })`. Rows as
  each game builds them: `option_rows` `build` + `group` (FireRed), `withCart` with our stand-ins for the cart's rows
  (Emerald: `rse.option_menu.CART`'s ROM words; Ruby / Sapphire: the native `rse/menus` manifest's `option.rows`, kept at
  once, not on the way out), the event tickets' row left out on Ruby / Sapphire. Another mod's row: the rows built once
  more with `Runtime.wantsHook` answering false for `ui.options.rows`; an id not in that set is a mod's, named from
  `ManagerState`'s `byId` (a row named for its mod: its spelling, tagged "Mod"). Words in a sentence's case
  (`Os.sentence`, `KEEP` for HP / FPS / GB...).
- **A mod's page** (`Os.modPage`): `ManagerState:schemaFor` / `optionValue` / `setOption` (which saves and emits
  `mod.options_changed`); `visible_if` chains are the tree (`depth`; a label's "- " dropped under a parent); `rebuild`
  after every change. `ManagerState.openOptions` wrapped (`__woobOsOptions`): ours on the scene host over the manager;
  our WOOBOS row (`src/options_row.lua`'s `api.inWindow`) opens ours inside the OPTIONS window.
- **The window** (`src/apps/options.lua`): a page stack; values cached (`refresh`: on show, after a change, twice a
  second -- the engine's `value()` builds strings); the shader picker lent a layer (`woob_shaderfx`) since the game's
  OPTIONS draws it; text options on `env.keyboard`; a divider with words over a row that starts a part (`p.divs`,
  worked out when `p.rows` changes: "Added by mods" over the first mod's row, MODS' sections by `row.section`). Test:
  `tests/optscreen_test.lua` (every Gen 3 game); drivers in the scratchpad: `opt_driver.lua` (toggles Modern Menus off
  and on, which writes it explicitly: restore options.lua after), `optrs_driver.lua`, `optdiv_driver.lua`.

### The MODS screen (`menuMods`)

A mod's own row in OPTIONS (WoobleDex, WoobleView, WoobleSpawns) calls `mod_manager.show({ game = game })` -- no session --
and at once `_mgr:openOptions(entry)`. The game's screen must never open for that: our page would lie over it and B would
land there. `shortcut` lends the mod a manager off the stack whose `openOptions` opens the page in our OPTIONS window (or
alone, on the scene host); `Mm.flush`, a frame later, opens the list when no page was asked for. The Game Boy games: the
carrier's own `openOptions` (`page`, `drop`).

`src/mods_screen.lua` (Mm, `env.modsScreen`) builds the engine's `ManagerState` off the stack (Gen 3 over a stand-in
like `mod_manager.show`'s: `save.options`, `restartWithMods`; `enter()` as the game's does, seeding its first
profile) and hands the OPTIONS window (`src/apps/options.lua`, model `kind = "mods"`, `model.top(ui)`) its pages: the
list by `category` (`SECTIONS`; `SAME` folds "Tools" into TOOL) with `row.section`, `row.badge`, `row.sub` (where it
stands: `isStaged`, `runsHere`, `state`, `error`) and `row.open` (its page); a mod's page (`on`, `options` ->
`Os.modPage`, `try` -> `toggleGen2Force` (its own confirm's `onYes` taken and asked in our words), `order` ->
`moveOrder` / `loadOrderList`, the facts, `perms`, the error). The mod's `description` is the `on` row's alone (the
facts carry none; there's no page-wide fallback: the window's card is a row's own `desc` or nothing). The card along
the foot (both screens) is measured by the font's `getWrap` and line height, held to four lines / a quarter of the
window, and scrolls a longer text inside a scissor (held 2.5 s at each end, 5 units a second; `st.descAt`); tests read
`st.descShown` / `st.descH` / `st.bodyH`. Turning one on or off is `loader:resolveToggle` (else
`ManagerState.resolveToggle`), its missing / conflicts / badVersion an OK sheet, alsoEnable / alsoDisable a Cancel /
OK sheet, experimental asked first, then `commitToggle` (the loader persists it in the engine's options file: tests
stub `loader._saveState`). Restart: `restartGame`; undo: `discardChanges`. The window's `ui`: `push`, `ok`, `confirm`
(`st.sheet`), `toast`, `close`, `refresh` (every page's `rebuild`). Takeover: Gen 3 wraps
`src.ui.game3.mod_manager.show` (`__woobOsMods`; Classic calls its `orig` with `bypass`, handing the caller's
`onClose` on); the Game Boy games register "ManagerState" (a carrier with no screen id; F10 again closes ours, as the
game's toggles; Classic pushes the engine's own). From our OPTIONS window (`Mm.inWindow`, set while it's open) the
pages go there. Tests: tests/optscreen_test.lua's MODS block (Gen 3), tests/gb_test.lua's. Driver: scratchpad
`mods3_driver.lua` (Emerald), `whichmove_driver.lua` (Red / Crystal: the Ether too).

### The staged scenes: an evolution, a catch's page, a nickname (`menuEvolution`, `menuCatch`)

The touch pad stays out over a scene (`pad(true, true)` in `Sh.frame`'s two scene branches), the scene laid in
`touchArea(viewport)` (upright: above the pad's buttons); a window's `W.noPad()` true -- the catch page's keyboard --
puts it away and gives the whole screen. A scene's input is `Sh.sceneInput(input)`: the game's, with every bound pad
button (`input.padBindings`) also read straight from the pads (`love.joystick`, the list kept by its count): Kanto
Gear's battle filter on `input.pollPads` eats A and some of the D-pad after a catch (it thinks the battle still at its
commands); a press heard both ways within four frames counts once. `woob_battle` is `shown()` while a scene is up
(`Sh.gearOpen("scene")`). Scenes never go to the Gear's screen (the owner's call): only the battle's menus do. Red / Blue / Yellow's stats card has five rows (`statsOf` gives five; the
window's `nStats()` by `#job.before`). A Game Boy Pokémon pictured as another species (an evolution's new one, asked
before the change) goes to WoobleSpritePack as a stand-in with that species over the Pokémon (`Art.pic`'s `standIn`,
kept per Pokémon and species), not the Pokémon itself, which the pack draws as it is.

The Game Boy games' are `src/gb/scenes.lua` over the same windows (the jobs built from the games' own pieces):
Gen 1's `src.pokemon.Evolution.evolve` wrapped (`__woobOsEvo`; `Evolution.apply`, its exact-level moves with a full set
through the game's `MoveLearnMenu`; `onDone()` after, the map's music unless `batch`); Gen 2's `Gen2EvolutionAnim`
registered: a carrier whose job builds the game's own `EvolutionAnim` off the stack for `commit()` / `pending`,
moves through `Mon.learnMove` / `game:learnMoveOn`, and answers `onDone({ canceled, evolved, learned, full })` (the
caller pops). A first catch's page: Gen 1's `DexEntryMenu` while a battle (`isBattleState`) has that species out,
Gen 2's `Gen2PokedexMenu` with `entrySpecies` + `newEntry` (src/gb/host.lua asks `H.caughtPage` first); its answer is
kept by species for the battle's question (`BattleState.askNicknameUI` -> a state that pops itself; Gen 2's
`askNickname` -> `phase = "resolving"`, `advanceQueue()`), since `catch.nickname` is asked before the page shows.
Naming: Gen 1's `NamingScreen` with a `mon` (pops itself, `onDone(name, true)`), Gen 2's `Gen2NamingScreen` of type
nickname (a blank name is `onCancel()`). The scene host runs on the Game Boy stack (`H.isTop`). Tests: tests/gb_test.lua's
scenes block.

- **The scene host.** A second instance of `src/townmap.lua` (main.lua `SC.host`, the shell's `deps.scenes`, `Ts`)
  on its own layer `woob_scene` (`Sh.SCENE_ID`, `Sh.sceneLayer`), opened by `Sh.openScene(appId, s, onClose,
  { scene })` (`ctx.scene` the model). Drawn by `Sh.frame` only while its layer is the stack's top (`Sh.sceneTop`;
  a game screen it opens -- the game's summary to forget a move -- draws over it), and before anything else: a
  modern menu under it isn't drawn (the shell's `gameAbove`). Its layer gone (a reset) closes it (`win.close`
  lets the game go). Gen 3 only (`H` refuses). In a battle the HUD hands the top layer no buttons (only to
  `evolution_scene` / `naming`): `Sh.frame` feeds `game.input` to it on a frame the game didn't (`sceneFedAt`).
- **The wraps** (`src/scenes.lua` Sc, at game.ready, once per process: `__woobOsEvo` / `__woobOsCaught` /
  `__woobOsNick`, the impl swapped per load, the game's own when ours can't open): `EvolutionScene.start`;
  FireRed / LeafGreen's `Pokedex.showRegistration` and Ruby / Sapphire / Emerald's `rse.pokedex.showCaughtMon`
  (the first catch's page); `Naming.open` for `CAUGHT_MON` / `NICKNAME` (not `hold`). Gates: `modernMenus` and
  `menuEvolution` / `menuCatch` (main.lua `MENU_OPTION`).
- **The evolution** (`src/evolve.lua` Ev: the game's steps without the drawing; `src/apps/evolution.lua`): sets
  `EvolutionScene.open` / `_mon` / `_onDone` (the battle's `EvoSeq` and the party ask `isOpen()`); the swap is the
  game's arithmetic stepped at 60 a second from the wall clock (speed 8, +2 a half-turn, past stopping at 128);
  `Evolution.apply` there (`job.before` / `job.after`: its six stats either side, for the stats card after the
  congratulations -- ours: the games show none; A finishes its counting, then goes on); `LearnMove.movesForLevels`
  after, asking through the window (`ui.say / ask / wait`;
  forgetting through `SummaryMenu.openMenu`, which the modern summary takes when it can); the music back as the
  game's (its NON_MAP song list); `ctx.done()` before `job.finish` (the game's onDone may start the next
  evolution). Silhouettes: a one-colour shader in `src/apps/scene_fx.lua` (Fx: the words' bubble, Yes / No,
  pictures, sparkles, rays). Particle pools as arrays, nothing made while drawing.
- **The catch** (`src/caught.lua` Cg, `src/apps/caught.lua`; the keyboard `src/keyboard.lua` Kb, `env.keyboard`):
  "dex" asks the game's `STRINGID_GIVENICKNAMECAPTURED`; the answer waits in `Cg.answer` for the battle's
  `catch.nickname` hook (main.lua: a name, `false` for no; once). Emerald's onDone gets the picture it slides
  back (`{ sprite = { img, x = 120, y = 80 } ... }`). "name" holds the naming screen's flag up with a stand-in
  `Naming._state` (callers compare it; `Naming.dismiss` from outside closes ours: `job.alive`), answers
  `onDone(name)` (the seed when nothing's typed) after the flag's down, and shows the game's
  `Storage.pcTransferMessage` for a catch to the PC. The page's data: main.lua `dexInfo` over `env.dex`.
- **HeartGold / SoulSilver** (`src/gen4/scenes.lua`): `Evolution.play`, `Dex.entry`, `Game4.naming` and `Game4.capture`
  stood in for once a process. The game waits on `game.battle`: the engine's own EvolutionScene stands there asleep
  (`woobOs`), the battle before put back at the end. A move to forget is our summary over the scene (`Mn.forget`, layer
  `woob_map` on top of `woob_scene`: `Sh.frame` goes on to draw it). A catch's page belongs to the capture under way
  (`Game4.capture` starts each with no answer); its nickname goes to the battle once, by the engine's `catch.nickname`
  hook. Any other catch: `Encounter.nickname` stood in for (`question`), Yes answered through `Game4.naming` with `given`.
  The box line is made by the battle's own `boxNotice` run on a stand-in, said on the page, and the battle's then skipped
  once (`c.told`). `Art.pic`'s `foot`: the empty rows under a picture's feet, the cart's height table (a/0/0/5; it matches
  all 493 pictures), so the page stands it on its floor. Test `tests/gen4_scenes_test.lua`.
- **Black / White** (`src/gen5/scenes.lua`): the same page for every catch (`caught = { mon, first, box }`). The box line is the
  cart's own, text bank 234 line 176, or 177 (Amanita's PC) once flag 0x96d is set, as the PC's script chooses it (a/0/5/7
  member 868); `deps.boxName` gives the box's name. There's no height table: `Art.foot(sp, mon)` reads a picture's empty
  rows back once, as the job is made. Test `tests/gen5_scenes_test.lua`.
- **Any other catch** (`Cg.again`): the battle's `Ui.askYesNo` while `Battle._phase` is `catch_nickname_prompt` ->
  the same page (`job.first = false`: the Caught stamp, `job.facts` from main.lua over `env.bx.info`, straight to the
  question). No: the battle's callback gets false. A name: true, and the naming screen it opens at once is answered by
  `Cg.given` without showing. The box is said on the page after either answer (`job.pcPages`), and the battle's own
  message then left out once: `Cg.takeTold`, `Ui.push` while the phase is `catch_pc_msg`. `Ui.beginCaughtDexScene`
  is skipped when the page has answered (nothing to slide back). The Game Boy games: `againPage` in
  `src/gb/scenes.lua`, a carrier in place of the question; the box is still the battle's own message there.
- **Upright** (`group` in `src/apps/caught.lua`): the Pokémon, the card, the words and Yes / No side by side under them
  (`Fx.bubble`'s `below`) are one group in the middle, laid out once from what each needs at most, so nothing moves from
  the question to the keyboard to the box's message. The card stays over the keyboard when it fits (the name on it as
  it's typed), else fades; the entry is left out when the picture would be too small. Wide, the Pokémon glides
  (`glide`) between its place by the card and the middle over the keyboard.
- **Tests:** `tests/scenes_test.lua` (every Gen 3 game). Drivers in the scratchpad: `evo_driver.lua` (each
  screen called directly, shots), `battle_driver.lua` (a Rare Candy's evolution over our Pokémon menu; a Master
  Ball catch to the PC, the nickname on our page reaching the battle), `evobattle_driver.lua` (a level-up
  evolution at a battle's end).

### The touch battle panel (the option `touchBattle`, off by default)

**HeartGold / SoulSilver** (`src/gen4/battlepad.lua`, `X._test.battlePad`): its own rules over the same page
(`src/apps/battlepad_view.lua`), one screen and upright only. The battle is read by the battle UI's own reader, that
option on or not (`Bu.peek(b)`, which leaves what the battle UI drew as it was; `Bu.follow(b)` the species met). While the
game asks it swaps its field for the lower screen; `Bp.shows` (inside the battle UI's wrap of `battle/View.draw`) lends the
battle `menu = "field"` and `asking = true` for the length of the draw, so the field, boxes and question stay, and what
the game says about a refused move takes the question's place. Buttons keep the numbers FIGHT, BAG, POKéMON, RUN and are
turned into the game's cursor (`CURSOR`), targets as they stand (`PLACE`); `send` presses the game's own `z` / `x` with its
menu sound left out. With Battle UI on too, its boxes and words stay and its buttons go. The game's lower screen isn't
drawn but still takes taps (`Battle.mousepressed`, the whole window as its size): the battle UI's `impl.tap` stops them while
our menu or the panel is up, and its keys press the game's own. Tests
`tests/gen4_battlepad_test.lua`; checked in-game by touch: wild, double, Safari.

**The pad's ghost.** WoobleView lays the battle out above the engine's touch pad while that's there, else down to the
window's foot. Before its 0.21.0 it has no `reserveBottom`, so putting the pad away for the panel took the panel's room,
the panel went, the pad came back, every frame (a player's report, 2026-12-29). `Bp.keepsPad()`: the pad is left
`enabled` but neither drawn nor pressed (shell.lua `ghostPad`) -- from the start when `deps.reserve` says false, else
once the room goes twice in 1.5 s right after the panel came; still no room: not in that battle.

FireRed, LeafGreen, Ruby, Sapphire, Emerald, an upright window: a battle's commands under its picture, after
HeartGold / SoulSilver's lower screen.

- **When** (`src/battlepad.lua` `wanted` / `room`): the option and Modern Menus on, a battle up, none of the game's own
  screens or ours over it, no touch skin, and at least 0.30 of the window's width in height between the picture's foot
  and the last safe row. A gimmick's scene (WoobleDex's `_gimmicks._state.scene.active()`, Galar Rising's
  `_test.dmaxUi.sceneOn()`: `Gm.scene`) covers the window after our render.hud: `deps.over` holds a second render.hud wrap
  (priority 2000) for the scene and `LIFT` seconds after, put on from the battle's draw (never inside the hook walk),
  and the panel is drawn there instead; its tap is A, which skips either mod's. FIGHT's Pokémon plays its picture's own
  frames only (`env.dexSprite` `calm`). WoobleView is told which rows are ours for the whole battle (`reserve` -> its
  `exports.reserveBottom("woob_os", y)`, each frame: 0.47 of the height the 3:2 picture leaves, at most 0.75 of the
  width; from about 1.31 tall for 1 wide), else it centres the picture by the foe's HP box and a big Pokémon sinks it
  into the panel's room (a WoobleView without it: the panel may stand aside for one). The foot is WoobleView's `exports.uiMap()` while it places the picture, else
  `Renderer:frameRects()` (`uoy + uvph`): the hud's own viewport is laid out for the touch pad on an upright screen and
  is wrong for a battle. Never while `Ui.bottomUIVisible()` says no (another mod has the battle's menu), nor with Kanto
  Gear on: main.lua's `SC.kantoGear`, which also takes its option out of the list (`SC.tree.define` at game.ready)
  and out of Settings (`env.touchBattle`).
- **It decides nothing.** A press puts the game's own cursor on it (`_menuIndex`, `_moveIndex`, `_target.cursor`,
  `Choice.cursor`) and hands the game's `Ui.handleInput` one A (or B): its rules, refusals and words are the game's.
  Words are tapped along with a real A (`mod.input:tap`). A quick second tap carries out the first at once; a finger
  slid off does nothing. A controller's directions go where they point on the panel (`NAV`, `SPOT`).
- **The bar**: `Ui._mode` reads "none" from inside `Ui.draw` (its first question, `Ui.statusHUDVisible`: other mods' wraps
  round the draw still see the menu that's open) to `Ui.voiceoverDim` (called right after the menus), so the game and WoobleView draw their one-window bar; our `drawMenuFrames` wrap writes the question in it. It is put back
  before `battle.overlay` (Galar Rising's DYNAMAX button is drawn there and takes its own taps) and if a draw fails. The
  tutorials that play themselves (the Old Man, Wally, the Pokédude) keep the game's menu; the panel only waits.
- **Other mods' moves**: Galar Rising's Max Moves and WoobleDex's Z-Moves stand in the Pokémon's moves only while the
  menu is drawn, so the buttons' names, types and PP are read there (`Bp.onDim`).
- **What a button press did**: R and L are `src/battle_gimmicks.lua` (Gm): WoobleDex's `Ui.__ndxGimmickUi` hub (`U.card`
  / `offers` / `press` / `cycle`; not a public API: every field is checked, its own button used without it), else Galar
  Rising's `exports.dynamaxButton`. Called straight, not by a made-up R: whose `Ui.handleInput` wrap is outside whose
  isn't known. While `Bp.hosting()`, theirs is neither drawn nor tapped (under OmniUI it's in its console, and stays).
  SELECT is a move held for `HELD` seconds (the game's `Ui._swap`, `MoveSwap.canStart`; not with a gimmick picked);
  START the pill between the balls (HP in a double battle; START when a mod takes `battle.menu_auxiliary`).
- **OmniUI** hides the battle's bar for its own console, which takes no touches: the panel comes up under it all the same
  (`deps.omni`, its overlay on), the console the info. Any other mod that hides the bar has the battle to itself.
- **Type Matchup** (`touchMatchup`): the type chart alone, as the party's matchups; set-damage moves only whether they
  hit; an unidentified ghost nothing; a double battle's move only when both foes say the same, each target its own.
  Limited goes by `mod.save` "met" (National numbers), species met in battles before this one: the Pokédex's "seen" is
  set as a battle starts, and by WoobleSpawns for one spotted on a route. A save without it starts from its Pokédex.
- **The look** (`src/apps/battlepad_view.lua`): one quad a button. `GLASS` works out the bevel and the light sweep a
  pixel at a time, every button handed the same line, so it's one light crossing the panel, turned at each edge;
  `PIXEL` the same on a grid of texels for the Retro themes. Places are taken from the vertex stage (`vPos`, window
  units), not `screen_coords` (device pixels: two or three a unit on a phone).
- **The lettering** (`src/battle_words.lua`): each word painted once (outline, gradient, shadow) into a canvas at the
  device's own pixels and kept, 140 at most. Goldman, M PLUS 1p Black for Japanese; Retro: Press Start 2P (its accented
  capitals drawn at full height with dots of our own, `MARK`) and x8y12pxDenkiChip. `tools/build_battle_fonts.py` cuts
  M PLUS to the letters Japanese games use. Korean: Black Han Sans, Retro Galmuri 11 Bold (cut to Latin and KS X 1001).
  Chinese and letters none of those has: the engine's own PlainPixel (`any` / `pixelAny`, `engine` in place of `file`,
  a second stroke for weight). `faceFor(s)` picks one per word; every face gets the outline and the gradient.
- **Words**: the commands from the game's own text (`gText_BattleMenu`, `gText_SafariZoneMenu`), so a translation mod's
  show; the English ones in WoobOS's language (`touch.*`).
- **Tests:** `tests/touchbattle_test.lua` (every Gen 3 game). Drivers in the scratchpad: `touchreal_driver.lua` (a wild
  battle by taps), `touchgim_driver.lua` (Z-Power, Terastallization, Mega Evolution, a move held), `touchreal2_driver.lua` (a trainer, a double battle, the Safari Zone; `TB_THEME`, `TB_LANG`, `TB_EFF`,
  `TB_DPI`), `TM_W` / `TM_H` the window; Android's shaders with `LOVE_GRAPHICS_USE_OPENGLES=1`.

### The last Ball (the option `lastBall`, on by default)

`src/lastball.lua` (Lb, `X._test.lastBall`) has the rules and no engine: which Ball is offered (the last thrown, by the
event `battle.ball_thrown`, kept in mod.save "lastball"; else the port's `first`), the Master Ball left out of both, the
offer read again twice a second (one kept table), SELECT, a tap's press, and a failure of ours = the game's own for good. Each
engine has a port (the shape is at the file's top):

| Engine | The battle | The throw | SELECT, at |
|---|---|---|---|
| GBA (`src/lastball_gen3.lua`) | `battle/ui` at "menu", wild, one foe up, no Safari / ghost / tutorial / link | `Ui.openBattleBag` with `bag_menu.show` stood in for, then its own `onBattleUse(id)` ; a full party and boxes get the game's words first | `Ui.handleInput` |
| Red / Blue / Yellow (`src/gb/lastball.lua`) | `BattleState` on top of the stack at "menu", `kind == "wild"` | the game's `BagMenu` made off the stack, that Ball's row chosen | `BattleState.update` |
| Gold / Silver / Crystal (same file) | the same, no contest / tutorial | `useItem(id)` from "submenu" | `BattleState.update` |
| HeartGold / SoulSilver (`src/gen4/lastball.lua`) | phase "choose", its page "field" or "command" | `b:useItem(n)` | `Battle.keypressed` |
| Black / White (`src/gen5/lastball.lua`) | the battle's coroutine at "commands" | the Bag chosen, then the Ball (`advance` twice) ; `Items.refused` shows the key grey | `Battle.press` |

Nothing else is ours: what the Ball costs, its shakes, the words, a page for the catch. SELECT works wherever the offer
stands, drawn or not (Kanto Gear has the commands: its screen has no key). Not while OmniUI has the battle, nor with a
party that isn't the player's (`Sh.lent`).

**The key** is one drawing, `V.throwKey` in `src/apps/battlepad_view.lua`, standing (picture over words) or lying (beside them) by its
shape, with SELECT's cap while the hints are shown. Three places: right of a narrower FIGHT on the touch panel, a third
column of Battle UI's command board (the question's box gives up `askRoom`), and by the game's own menu
(`src/apps/lastball_view.lua`, its own instance of the view) in `AREA`, the game's pixels: picked from pictures of each menu so that no
word, Pokémon or box is under it. HeartGold's two pages and both screens of Black / White have a spot each.

**Measures cost.** `Renderer:frameRects` makes a table of 1.5 KB: asked each frame it was all of a GBA battle's garbage with Battle
UI or Touch Battle on. `rectsOf` in both keeps it until the scale or the window changes, half a second at most.

Tests: `tests/lastball_test.lua` (the rules, no cart); each engine's answers in the battle UI's four suites. In-game drivers:
scratchpad `lbs.sh "tag game driver SIZES ENV=.."` with `lb3_driver.lua`, `lbgb_driver.lua`, `lb4_driver.lua`, `lb5_driver.lua`.

### A battle's menus on the Kanto Gear's screen (the option `gearMenus`), and the catch chance

- **Taking the Gear's screen.** Kanto Gear offers other mods no drawing; its one lever is a registered spec's
  `shown()`: while any spec says so it stands down everywhere (no drawing, no push, no input, its HP boxes back
  on the game's screen). `src/kanto_gear.lua` registers `woob_battle` (`available()` false: never in its store)
  whose `shown()` is `Sh.gearOpen("battle")`.
- **Where.** `src/menus.lua` passes `gear = true` to `Sh.openFull` for a battle's Bag (and the Pyramid's),
  party (battle_switch / battle_faint) and summary while the option's on (`deps.gear`: the option and
  `Gear.bound()`; `Mn.gear` the tests' stand-in). `openOnGear` (shell.lua) opens the window on
  `src/gear_panel.lua`'s host in battle mode (`Gp.openBattle` / `closeBattle` / `isBattle`) only when the Gear
  shows a screen of its own (`Gp.battleReady()`: a separate display, or its combined layout `seen`); else the
  usual full-screen host. No stack layer: the battle asks its menus itself and hands them its buttons
  (`Sh.feedHost` -> `Gp.input`); `Sh.menuHost()` is where `Mn.closeOurs` finds it. A Gear app open there
  (locked in a battle) is closed under it and made again after (`gearApp`, `Gp.reopen`).
- **The DS and the Game Boy games** (2026-12-31): `src/gear_setup.lua` (`SC.gear` in both mains) makes the panel before the
  shell and hands the tiles over at `game.ready`. Their battles don't hand a menu its buttons, so `openOnGear` puts
  `GearLayer` on the stack under `Sh.MAP_ID`: not opaque (`H.opaque` clears the Game Boy stand-in under it too), it takes the
  buttons and the battle waits, drawn. Same id as the full-screen host's layer, so `H.cover` / `H.forward` work as ever;
  `Sh.hostOpen()` counts it there. The game's own Bag / party panel isn't drawn meanwhile on the DS games, Battle UI on or
  off (`deps.away` in `src/gen4|gen5/battleui.lua`: `Bu.hide` answers for the words, `impl.view` puts the panel by).
- **Which side.** Kanto Gear gives a battle's commands its larger side and can swap back in the frame between a command and
  our menu: `Gp.openBattle` takes the layout before (`was`) when it changed under `SWAP` seconds ago and was the larger.
- **The text size round its draw** is saved with `K.textSet()`, the size set. `K.textScale()` has a phone's lift of small
  words in it: put back from that, every word grew 12% a frame while a tall panel was up.
- **Another mod's answer has a price.** Kanto Gear's to a battle hook is 6-13 KB of tables: Battle UI asks about the caught
  mark four times a second (`marked`), never each frame. The same for the engine's `Renderer:frameRects` on Red / Blue /
  Yellow (`rectsOf`: asked again when the window or the scale changes).
- **Drivers:** scratchpad `hg_tiles.lua`, `hg_gearbattle.lua` (`BUI=`), `gbgear_driver.lua` (`BU_PART=gear`), `bw_tiles.lua` and
  `bw_menubattle_g.lua` (inside `kgwrap.lua`), `meter.lua` (our frame's garbage by the second, `WHO=1` / `LINES=1`) with Kanto Gear's
  `display_mode` set to combined; on engine 0.4.35 through `ssgo435.sh` / `carno435.sh`.
- **The look.** Page `BATTLE_PAGE` 160 x 144 units (the Gear's own 10:9), a 720 x 648 picture on a separate
  display (the Gear's shape: its bars don't jump when the two take turns), text x1.35 (`K.setTextScale` round
  the Gear's draw, capped at 1.6). At 160 wide the party, Bag and summary take their narrow layouts; the Bag's
  `B.compact` (set by the window from `ctx.gear`) draws the pockets as their pictures (under `K.themeHold`: `type_art`
  halves its pictures in the dark themes, for the ones behind the glass; a picture that's a label is held), the pocket's name as
  the title, rows 15 tall, its menu's rows 14.
- **The catch chance** (`Bg.catchChance(c, id)`, `Bg.chanceText`): the engine's `Catching.catchOdds` (`a`,
  0..255) through the shake check `b = floor(1048560 / sqrt(sqrt(16711680 / a)))`, four rolls of 0..65535:
  `(b / 65536)^4`. nil in a trainer battle, two foes, the Safari Zone, a ghost, the tutorials (Old Man,
  Pokédude, Wally), with a `catch.rate` hook wrapped (`src.mods.Runtime.wantsHook`). Worked out per Ball when a
  pocket's rows are made (`src/apps/bag.lua` `rowsOf`), drawn as a chip on the row and a line on the card.
- **Tests / driver.** `tests/menus_test.lua` (the chance against the formula and 20,000 rolls; the Gear's Bag:
  no layer, `woob_battle` shown, input, the battle's answers unchanged, no screen of its own -> full screen,
  the field's Bag never there, the battle's party, garbage). Driver scratchpad `gearmenus_driver.lua`
  (FireRed; a stand-in display keeps the pushed frames as PNGs).

### The typeface

Inter 4.1 (https://github.com/rsms/inter, SIL Open Font License; `assets/fonts/inter/` with its `LICENSE.txt`,
credited in the README): `Inter-Regular.ttf` for words, `Inter-SemiBold.ttf` for `K.bold` (drawn once in it; without
the face, twice a hair apart as before). Both mains' `makeKit` pass `deps.fontFile(bold)` (inline: main.lua's
function is at 200 locals); the kit's `font(px)` loads the face at each size, cached per size and weight (and per
`K.exactFonts`), and falls back to LÖVE's own if the file won't load; the Plain Pixel fallback for kana / CJK
attaches as it did. Every size made from one of our files shares one FileData (`deps.fontData`: main.lua's
`fontData`, read through `mod:read` and made with the TWO-argument `love.filesystem.newFileData(bytes, name)` -- the
one-argument form is a call the mod sandbox has removed: it logs and lands in the mod's compat report); the engine's
own fonts (Plain Pixel) still go by path. The tests' stand-in `newFont` takes any non-number as the file. Against LÖVE's own: the same line height within a pixel, the baseline a pixel lower, words
about 5% narrower, the SemiBold about as wide as the Regular, so nothing laid out for the old face overflows
(SHOWCASE_TEXT=130: the same two R-Bay clips with either face, nothing new). The tests' stand-in `newFont` takes
both `(size)` and `(file, size, ...)`; desktop_test checks the files and what the kit asks for. Only WoobOS's own
text: the game's dialogue, battle text and the engine's menus are the engine's (no font hook for mods).

The other typefaces (Settings > Display > Typeface, setting `typeface`; `src/typefaces.lua` Tf, made in both mains
before the kit): Galmuri11 (the Retro themes'), DotGothic16, both with kana and kanji, Nunito, Rubik, Lexend, each in
`assets/fonts/<dir>/` with its `OFL.txt`. `tools/build_fonts.py <dir>` makes them from Google Fonts' copies
(github.com/google/fonts `ofl/<family>/`; Galmuri11 from its own release; needs `fonttools`, kept out of the system
Python: a venv): LÖVE loads a variable font's default weight only, so each is cut to Regular 400 and SemiBold 600
(DotGothic16 has one weight: its bold is drawn twice a hair apart; Galmuri11: below). Offered only with every letter the language's words use (`Tf.letters(code)`: the
words' letters and digits, accented Latin, Greek, Cyrillic, kana, CJK, Hangul; not signs), asked of the face's
rasterizer once per face and language (`love.font.newRasterizer(...):hasGlyphs`); Inter always (Plain Pixel writes
its kana). A saved face the language lacks is Inter until it's back (`Tf.refresh`, on a language change, the setting,
and once a second; `K.resetFaces` makes the kit's fonts again). What a face lacks (no arrows in any of them) comes from
Inter of the same weight, then Plain Pixel (`Tf.fallback`). Their metrics differ from Inter's (ascent 0.94-1.16 em
against 0.97, line height 1.19-1.45 against 1.21): `deps.metrics()` -> the kit lifts text by the ascent's difference
(`lift`; `liftMid` where it's centred on the line height: the type badges, the plates) and sets each font's line
height to Inter's (`setLineHeight`), so wrapped lines step the same. The row's chip shows short names (DotGothic).
A saved id that stands for another face (`MEANS` in typefaces.lua: `pixelify` is `galmuri`) is replaced in the settings
when Tf is made, in `typeface`, `typefaceAuto` and `typefaceBack`: Settings reads the setting itself, and the way out of
Retro compares the first two. desktop_test checks the files, the offer by language (a stand-in for the glyphs), the kit's fonts from
the chosen face and Inter in a language it lacks; in-game, scratchpad `faces_driver.lua` (the settings file changes:
put back from the run's backup).

Galmuri11 (https://github.com/quiple/galmuri, OFL, no reserved name) is there for its digits: in Pixelify Sans 2 and 8, 6
and 8, 5 and S were nearly the same picture, and players misread prices and HP. Measured as LÖVE draws them at 12 to 56
px (the share of two glyphs' pixels that differ, the best of small shifts), 2/8, 2/Z, 5/S, 3/E, 6/8, S/2 and G/6 are 29 %
apart or more in both weights, against 4 to 41 %; 8/B, which no number needs, 13 to 44 % against 2 to 12 %. `galmuri()` in
`tools/build_fonts.py` makes its two files:

- **The em is 14 dots, not 12,** with Inter's ascent and line height (0.97 and 1.21): its capitals are 11 dots tall, 0.92
  of its own em, and would fill a row. So it's as wide as Rubik and its capitals stand on Inter's baseline, and neither the
  kit nor code that centres a text by `getHeight()` needs to know. A dot is a whole number of pixels at 14, 28, 42 px;
  between them FreeType's hinting evens the strokes out.
- **Strokes a quarter of a dot thicker:** at 1080p a dot is two pixels, and grey captions came out thinner than in the
  other faces. Not Hangul and kanji, which have a single dot between their strokes.
- **SemiBold** is the same drawing, its upright strokes half a dot thicker again, each letter half a dot wider. Not
  Galmuri11's own Bold: 6/8, 8/B and G/6 are 3 to 12 % apart there, and it lacks kana and the French ligature. Drawing the
  Regular twice made small letters touch (the type badges).
- **The ellipsis** is on the baseline: the source has it at mid height, as Japanese does.
- **Letters:** Latin to Vietnamese, Greek, Cyrillic, kana, signs and arrows, JIS level 1's kanji and KS X 1001's Hangul,
  1.56 MB; the SemiBold without kanji and Hangul, 0.21 MB: `part` in `FACES` puts the Regular behind it. Level 2's kanji
  come from Plain Pixel; a language file that uses them gets DotGothic16 in the Retro themes.

`Galmuri11-Bold.ttf` beside them is the battle panel's (`tools/build_battle_fonts.py`).

### The atlas: the types, badges, pockets, the Poké Ball, stars, signs and chips

One picture for everything drawn from art rather than shapes: `assets/ui_atlas.png` and its map
`src/ui_atlas.lua`, both made by `tools/build_atlas.py` from the sources in `tools/atlas/`, all from the owner:

- the types' symbols by the game's id, `type00_normal.png` .. `type18_fairy.png`: the white symbols of Elginive's
  Scarlet / Violet type icons (https://github.com/Elginive/pokemon-type-icons, "free to use", credited in the
  README), cut from its one SVG sheet with Inkscape -- the background, title and coloured circles taken out (class
  `st21` is the white shapes), rendered on clear at 4466 px wide, each circle cropped by its centre (r 216), the
  alpha its shape; `type09_unknown.png` the "???";
- `type_badge.png`: the blank pill a type's name is written on (`typeBadge`, made white, tinted per type);
- the pockets' pictures `pocket_items / key / tm / berries / pyramid.png`, `ball.png` (the Poké Balls pocket's and the
  turning watermark, and the trainer card's ball on its front and sticker: `K.sprite("ball")`, the shapes only without
  the atlas), `star_full / star_blank.png` (the trainer card), `star4.png` (every sparkle), `star3.png`
  (packed, not used yet), `male / female.png`, `chip_atk / chip_def.png` (the matchup chips: a dark disc with a
  sword / shield on a white pill).

Change a source and run `python tools/build_atlas.py`; the tool and every source are in `.modkitignore` (a new
source needs its own line). Each picture is trimmed and fitted into a cell (256 px squares: symbols, pockets, the
ball; 256 x 96: the badge's pill; 256 x 128: chips; 128: the four- and three-pointed stars; 64: the card's stars and the
signs), a sixteenth of the cell left round it, centred, cells packed in rows. The symbols are made white
silhouettes (tinted where they're drawn), as is the badge's pill; the chips keep their colours; a white picture's clear pixels
are white, so tinted or mipmapped there's no dark fringe. Map: `name = { x, y, w, h, fill, pw, ph }` (`fill`: the
pixels its longer side spans; `pw`, `ph` the picture's own size, centred in the cell).

- Loaded by the kit the first time a picture is drawn (`deps.atlas` in both mains' `makeKit`: inline, main.lua's
  function is at 200 locals): `love.graphics.newImage(mod.assets:path(...), { mipmaps = true })`, linear.
- `K.sprite(name, cx, cy, size, turn, c, a)`: `size` units across the longer side, white tinted through `K.col`
  (the theme maps it, as the shapes it replaced); `c == false` draws its own colours. `K.spriteAt(name, x, y, h, c, a)`
  -> its width (laid out by its height); `K.spriteAspect(name)`; `K.sprite3(name, x, y, w, h, c, a, capL, capR)`: a
  pill stretched to w (its ends kept, capL / capR of its height -- default 1 and 0.5, the chips' disc -- a one-pixel
  column from the middle stretched between; a name always sliced the same way: its quads are kept by name). All false / nil without the atlas or the name: every caller keeps its shapes (headless
  tests run on them).
- Where: `type_art.lua` (`Art.type`, the scatters, every pocket's picture; an unknown type Normal's, an unknown
  pocket the Items'), `K.ballMark` (the turning watermark: the summary, the Pokédex, the GTS, the Hall of Fame,
  Ribbons, the catch page), `K.sparkle(cx, cy, r, c, a, turn)` (every four-pointed sparkle: `Fx.star` and the
  copies in the summary, the party, R-Bay, Slots, the GTS, Errands; the Boxes wallpaper's fan-mesh stars stay),
  the kit's ♀ / ♂ (`sexLines`: in texts and `K.sexMark`; the summary's, the Hall's, the Pokédex's and Boxes'
  own marks hand over to `K.sexMark` while the atlas is there), the trainer card's stars, the party's matchup chips
  (`multChip`: `sprite3` tinted by the multiple's colour, the text on it).
- The type badges: `K.typeBadge(name, c, x, y, h, a)` -> width | false and `K.typeBadgeW(name, h)` -> width | nil:
  the blank pill (`sprite3`, ends 0.42 of its height) in the type's colour, the name on it in the SemiBold, white,
  upper-case (`K.upper`: ASCII and UTF-8's C3 A0..BE, so é -> É and æ ø å -> Æ Ø Å; kana as they are; kept per name),
  `h * 0.54` big, half a height of room each side, at least 1.8 heights wide; in every language. Every type pill
  tries one first (the summary's, the Pokédex's, the Hall's, Boxes' preview, the GTS's, the catch and evolution
  pages', the party's lead card -- in the field and a battle's switch: the badge alone, the other cards keep their
  square symbols; their width sums too), else its own pill (no atlas: headless).
- desktop_test checks the map against the PNG (its size, every name drawn, each cell inside, `fill` = the longer
  of `pw` / `ph`) and what each drifting field asks the atlas for.

### The look: type pictures, the Bag's, the chips, the sell card

- `src/apps/type_art.lua` (`env.typeArt`, both mains; the atlas's pictures first, see above): a vector picture for each type (the game's ids, 9 the
  "???") and each pocket, built of convex pieces, circles and lines in a -1..1 box (the flame a traced concave
  outline, `love.math.triangulate`d once: `flameTris`); each painted once, solid white, into a 256 px canvas
  (msaa 4, a plain one if that fails; drawn faded piece by piece, overlaps showed as seams), then drawn from it
  tinted and faded (`Art.type`, `Art.pocket`); `Art.scatter(kind, key, b, clock, c, a)` a drifting field of
  twelve, upright and swaying (spinning turned flames and drops upside down). Headless (no canvases) the pieces
  are drawn straight. No closures in a picture's function (one made 0.53 KB a frame): helpers at factory level.
- The summary (`boxes_summary.lua`): "Pokémon Info" (`sum.title`) centred in the top bar, clear of the way
  back and the arrows; its first type's field and its second's large, peeking from the bottom-right corner.
- The Bag (`bag_view.lua`): the pocket's field over the backdrop, its picture a garnish peeking from the
  detail card's bottom-right corner (clipped to the card); the
  chosen row a pale accent fill with an accent edge (the summary's Forget Move); selling's question is
  `ui.sellAsk` (`B.prompt.sell`: the item, quantity, price each, total, money) drawn by `drawSell`, a yes / no
  underneath.
- The party (`party_view.lua`): `chip(s, x, y, h, size, c, mark)` with a check / cross / dot for the tags and
  In Battle; the team's badge a larger disc. The bubble (`drawPrompt`) wraps clear of the arrow (9 units) and
  drops to a smaller size when a page would take more than 45% of the screen.

### The map's objectives (`mapObjectives`)

The Game Boy games' are `src/gb/objectives.lua` (the same `Ob.at` answers, wired in src/gb/main.lua's map3d block):
Gen 2 walks each map's object / sign / step / scene / callback scripts in `data.gen2Scripts` (every `script` field
but `jumpstd` / `callstd`'s, so `sdefer` too): `verbosegiveitem` / `giveitem` (Key Items pocket or `HM_`, done by the
first `setevent` after), `loadtrainer` by class (`LEADER2` / `ELITE2`, done by the event set after the battle),
`pokemart`, `special` by `specialOrder` name (`PEOPLE2`), `trade` (done by `save.tradeFlags[trade]`), the story by
where `BEATS2`'s events are set; a map's place is `"lm" .. landmark` when an outdoor map has that landmark, else the
place its warps reach. Event flags read the World's `events:get` for the save in play, else the save's kept bytes.
Gen 1 has no script bytecode: leaders / Elite Four from the maps' `trainerClass` matched in `data.scripts.victories`,
key items from `data.scripts.init`'s talk command lists (`give_item`, the next `set_flag`), key items lying in the
maps, `GIFTS` (closures' gifts by hand), marts from `text_pointers` with `mart`, trades from `trade` rows, `BEATS1`
(the Gen 3 story's words); a map's place is the outdoor map of its Town Map location (same name, else the nearest).
Red at Mt. Silver: the object whose own script `loadtrainer`s class RED, a story entry done when both his object's
flag (`EVENT_RED_IN_MT_SILVER`: set at a new game, cleared by the Hall of Fame, set again when he's beaten) and
`EVENT_BEAT_CHAMPION_LANCE` are (`all`). The Lucky Number Show is its own kind (`lucky`).
Tests: tests/gb_test.lua's last block (`OBJ_DUMP=1` prints every place's list).

HeartGold / SoulSilver's are `src/gen4/objectives.lua` (test `tests/gen4_objectives_test.lua`): every map's objects, signs, steps
and arrival scripts, read with the engine's own command tables (`field/Opcodes`, `field/ops/Index`: names and widths, nothing
run), about 0.2 s in 3 ms slices, begun the first time the map asks. Every branch is followed but the other version's
(`GetGameVersion`), each way with what it holds: `0x8004` is the item the shared scripts hand out (`CallStd` 2008 / 2033),
2048-2050 open a Mart, 2052-2054 a counter by number, `0x8001` a vending machine's choice. A thing's mark is the first
flag its script sets after, else a variable moved on; flags a new game starts with (script file 149) hide somebody and
are never one. Leaders go by trainer class and `badgeSet` (the Dojo's rematches left out), the Elite Four by their
rooms' flags 228-231, `BEATS` by hand: the flag or variable each beat's own script sets. Stock is worded from item numbers,
never names.

`src/map3d/objectives.lua` (Ob) reads each map's own scripts once per game (objects', signs', steps' and map scripts,
their `goto` / `call` jumps and the scripts a `trainerbattle` goes on to; never the shared `Common_` / `Std_` /
`EventScript_` ones): key items from `additem` or the obtain / find / received std routines (0, 1, 9) with the item
in VAR_0x8000 (Key Items pocket or an HM, named with its move by `Pokemon.moveFromTmItem`; the event tickets left out),
done by the first `setflag` after it, else the Bag; LEADER / ELITE FOUR trainers (a rematch's team once), a Gym's
done by the map's `FLAG_BADGE0n_GET` wherever it's set; `pokemart` floors and shops named from the map's id; people
by the special they call (`ChooseMonForMoveTutor`, the Relearner's, the Deleter's, `NameRaterWasNicknameChanged`, the
Day Care's, `CreateInGameTradePokemon`, the Lottery), a house's map name (`NAME_RATER`) or an object's own script's
label (`PERSON_LABEL`: Ruby / Sapphire's Name Rater lives in HOUSE2); a Mart, a Center's counter or the League's
lobby (`POKEMON_LEAGUE`, `_1F`) is "Poké Mart"; the story's beats placed
by `BEAT_AT` (src/story.lua's ids, the first map of each list that exists), done from `Sy.reached`. Flag names from
the constants' `byName` (their `byId` lacks the system flags). By section (`regionMapSectionId`, the 3D map's place
ids). `src/map3d/objectives_view.lua` draws the card in the scene's `glass`; the scene's `drawObjectives` puts it at
the top right, `min(86, 40%)` wide, down to the place's card, and asks `Ob.at` again on another place or every 2 s.
Too long for that room, `V.fit` runs the entries without a box (shops, most people) together a line at a time (made
when the list or the room changes: `st.objFit`), before "+N more".
Tests: tests/gps_test.lua's last block (all five games). Driver: scratchpad `objmap_driver.lua`.

### The switch screen's matchups

`Pt.matchup(c, mon)` (src/party.lua) -> atk, def, for the party's `battle_switch` / `battle_faint` cards
(`card.atkK` / `card.defK`, made with the cards in src/apps/party.lua, never in a draw): the foes are battlers 1 and 3
alive (`State.isAlive`); the sword the best `Types.effectiveness` of its damaging moves (power > 0; Hidden Power by
`Damage.hiddenPower`'s type) on each foe's `type1` / `type2`, nil with none; the shield the worst of each foe's types
on its types -- the battler's own when it's the one out (Color Change, Conversion), else its species'. Types only,
by the owner's choice: no abilities, weather or items. The view's `matchChips` (row: beside the type badges, the HP
10 units shorter to make room; the lead's big card: centred under its type chips); the multiple's words a constant
table by 4 x the multiple. Tests: tests/menus_test.lua's last block.

### The party's border and two trading places

`party_view.lua`'s `drawRing`: the chosen card's border, eased to its place and size (`mv.rx .. rh`, rate 22 as the
Bag's) and drawn over the cards; another party (`mv.ringP`) starts at its own card, and it's out while Confirm has
the focus. SWITCH (`party.lua`'s `swap`): the model trades at once, and `P.swap = { a, b, oldA, oldB, at, T }` keeps
the two cards as they were for the view to play (only when the two really traded). `swapping(P, i, card, clock)`
gives each of the two slots the card to draw and sets `mv.pop` (the picture's size: out over `OUT`, in over `GROW`
with `K.outBack`) and `mv.words` (everything else on the card), the second slot `EACH` later, the pane's colour
crossing from the old type's to the new. `Pc.tick` plays the `land` haptic at `LAND` and drops it at `ALL`; input
isn't held up meanwhile. The Game Boy games have it too (the same window). Tests: menus_test, gb_test. Driver:
scratchpad `swap_driver.lua`.

### The party on a phone held upright

`party_view.lua`: `P.tall` when the page is narrow and each of the six rows gets `TALL_MIN` units (more at a bigger text
size); never on the Kanto Gear's screen (`P.compact`). `tallCard` in place of `rowCard`; the top's buttons, the menu, the
prompts are bigger with it. The Bag's `B.tall` does the same for its rows and menu; the summary draws itself zoomed
(`K.textZoom`, `ZOOM` / `ROOMY` in boxes_summary.lua).

**Dragging a card** (`Pc.pointer`, from `W.pointer` in menus.lua, which also does the Bag's and the summary's scrolling
now that the window has a pointer of its own): past 4 units a card is in the hand (`P.drag`), only where the game's own
menu offers SWITCH for it (`Pt.actions`: START's party, two or more, not the Battle Pike); let go on another, `swap` as
SWITCH's; anywhere else, a button, a second finger or a cancelled touch puts it back. Cards of one size slide to
their places (`P.glide`, `GLIDE` seconds); wide, the lead's big card and a row trade as SWITCH shows it (`P.swap`).
The view hands the cards' places over in `P.gx .. P.gh`.

### The pages' width upright

`Tm.PAGE.portraitWidth` 132 and the PC's / WoobPad's 146 (they were 160 and 180 until 2026-12-29: players found the UI
small on phones). The page's height still has to fit, so only a tall screen gets them: 9:16 is about 146 / 182 units
across, 9:20 132 / 146; a tablet is as before. Check a new window at 540 x 1200: scratchpad `phone_menus.lua`,
`phone_show.lua` (the showcase in a phone's window) through `carno.sh`.

### A phone's sizes: the shared parts

A page with `phone = true` (`Tm.PAGE`, `D.PAGE`, `D.PAD_PAGE`; not the Kanto Gear's, nor the battle and START panels) turns
the kit's phone sizes on: `K.tall()` upright and past 1.6 times as tall as wide, `K.big()` also a phone on its side played
by touch (`K.setPhone`). Everywhere else each of these gives back what it was given, so a wide screen is unchanged.

| Part | What it does on a phone |
|---|---|
| text | sizes under 6.4 units lifted, the smallest most (`eff`); `K.textAt(s)` for an exact one, `K.textZoom(z)` for a block |
| `K.tap(h)` | a row, a button, a menu's row: 14 units at least (44 dp on a 412 dp phone) |
| `K.tabH(h)` | tabs and chips: 12 at least |
| `K.navH(h)` | the top row's buttons: 13 |
| `K.pill` / `K.pillW` / `K.arrowPill` | the one Back / Close / action button and previous / next arrow |
| `K.menuGlass` | a menu over other words: nothing shows through |
| `K.hitAt` | a tap beside a small target (under 16 units) still finds it; a direct hit wins |

A window uses these, never sizes of its own. Its row height is in its draw, its hits and its scrolling: change all of them.
The windows' strip and menu bar are `D.screenLayout`'s (`tall` ones). `page.tallWidth`: the PC's and WoobPad's bezels are
thinner on a phone and the page narrower by as much. Measure with scratchpad `one_show.sh <tag> <scenes>` / `phone_menus.lua`:
`audit.txt` has each picture's smallest text and targets in dp, clips and overlaps; `touchsize.sh <tag>`: every screen,
upright and sideways, the small targets listed.

**On its side** (`K.side()`: a `phone` page wider than 1.7 times its height, `MV.phone()`: a phone with nothing but touch):
the page is shorter (`page.sideHeight`: 134 the menus', 172 the PC's, 138 WoobPad's), so all of it is bigger, and `K.tap` / `K.tabH` /
`K.navH` give 12 / 12 / 11. The PC's chin is as thin as its W with the hints away. What no longer fits scrolls (Settings'
sections and languages) or goes beside (an errand's pay). `K.big()` is either way round.

### Never locked out of the touch pad

- **The game's TOUCH PAD option** is read by the engine's `TouchControls:applyOptions` into the same `enabled` the shell's
  `pad()` puts away and back. `followSetting` (src/shell.lua) wraps `applyOptions` (`TC.__woobOs`) so that a change made
  while the pad's away -- our own OPTIONS -- is what it goes back to. `Sh.padSetting()`: the option as the player left it.
- **Turned off by touch alone**, the OPTIONS window asks first (`touch.hideAsk`; `Hk.touchOnly()`).
- **The way back**: `src/touchkeep.lua` (`X._test.touchKeep`). With the option off, the engine's pad `active` (a phone) and
  `touchOnly()`, a touch brings up "Show Touch Pad" at the screen's foot for five seconds; tapped, it turns the option on
  and keeps it. Drawn after everything else (`Sh.rescue`), only where the game waits on buttons (`Sh.padWanted`: not
  over a screen of ours played by touch). The touch that brought it up goes on to the game.
- **A screen that can't be drawn** has nothing to tap: `Tm.failed()` / `D.failed()` make `needsButtons` say yes, so the pad
  stays out and B leaves. The naming keyboard too.
- **What's left in the engine's pad** (`ghostPad`'s stand-ins) undoes itself once the shell hasn't drawn for half a second:
  the game left in the middle of a battle.
- Test `tests/touchkeep_test.lua`; driver scratchpad `tk_driver.lua` through `carno.sh` with `POKEPORT_TOUCH=1`.

### Button Hints

Option `buttonHints` (auto / on / off), read with the text size (`SC.hintMode`) and at once from Settings.
`K.setHintsShown(fn)` / `K.hintsShown()`: the hosts leave out their strip while it's false (townmap.lua `foot()`, the
desktop's upright chin, WoobPad's foot, a phone call's keys) and the window gets the room. Auto is
`Hk.touchOnly()`: no controller connected, and the touch pad the last thing pressed, or a phone where no key has
been. `K.hints` draws a list too long for its one row smaller (down to 0.66) before it lets one drop.

### The party's look (round two)

- `Pt.card` (src/party.lua) adds `expK` (0..1), `expText` (`party.toNext`), `nature`, `ability` (titled), `itemTitle`;
  `t2` nil when it's `t1` again. The view (`party_view.lua`): `typeBadge(id, x, y, s)` (WoobleDex's look: a
  rounded square in the type's colour, a darker rim, `Art.type` in white), `typeChip` (badge + name),
  `leadBadge` (a gold medal with a crown, slot 1 unless a team's number is there), the backdrop's two `Art.pocket("POKE_BALLS")` in `BALL_BG` (the eased type colour, a kept table set each
  frame); the lead's facts (`fact`) only while they fit. Title `party.title`.

### The mailbox, the Battle Pyramid, Teachy TV

- **A mod's `package.loaded` is its own**, not the engine's: an engine module is `engine(name)` (main.lua's
  kept `require`), never `package.loaded[...]` (that read nil for Teachy TV, Link, LearnMove, the scripting
  space; all moved).
- **The mailbox** (`onChoose`, the PC's give-mail): "choose" with `onChoose` is ours; A calls it and ours stays
  open; the mailbox answers through `PartyMenu.showMessage` / `close`, which reach ours.
- **The Battle Pyramid's bag** (`src.ui.game3.rse.pyramid_bag`, wrapped: show / isOpen / close / handleInput /
  update / draw): `Mn.openPyramid` for field, battle (with `onUse`) and "choose_toss"; ours with `m.pyramid`:
  one page "PYRAMID" from `Pyramid.bagLists` (compacted first), the actions as its `ACTIONS`, USE in the field
  only for an item on a Pokémon (else Dad's advice), GIVE / USE with the item lent to the party in a bag of
  its own (`Bg.pyramidLend`: what the party used put back with `bagRemove` / `bagAdd`), TOSS through
  `Pyramid.bagRemove` with the row's slot, SELECT moving within its lists, battle use as the Bag's. Closed:
  a battle's use is `onUse(id, slot, moveSlot, used)` then `onClose()` (its close(after) order).
- **Teachy TV** (FireRed / LeafGreen): its lessons drive the game's bag / TM Case / party menu by pressing keys,
  setting `BagMenu.cursor`, reading `BagMenu.list()`, with their own layer on top (`drawUnder`):
  - `Sh.frame` draws a modern menu under a `drawUnder` layer; the host's input guard lets a press through after
    an empty input in the same frame (one empty input and one press a frame; `presses(input)`).
  - Its Bag lessons: `bagOurs` takes a Bag while Teachy TV is suspended (`m.demo`): `m.sync` follows
    `BagMenu.cursor` (also just before a fed press, in the `handleInput` wrap); `BagMenu.list` is ours.
  - Its TM Case lesson: `src.ui.game3.tm_case` wrapped; `Mn.openTmDemo` opens ours on the TM page only
    (`lockPocket`), its words (`TmCase.mode == "message"`, `TmCase.messageText`) mirrored into our bubble
    (`m.mirrorText`), its close ours.
  - The Pokédude (its battles, the Old Man's lesson): `BagMenu.showPokedude` / `PartyMenu.showPokedude`
    wrapped; `Mn.openPokedudeBag` / `Mn.openPokedudeParty` open ours with the game's plan (`POKEDUDE_PLANS`):
    `src/apps/bag.lua` / `party.lua` play it a frame at a time (`pdStep`: an item's row chosen, a key pressed
    through `Bc.input` / `Pc.input` with `pdFeeding`, "exit" / "use"); real input only B (not the Old Man's,
    `noInterrupt`) and the words. Answers: `onItem(id)` / `onCancel()`; the switch's `onSelect` as a battle's;
    the item's `onUse(realSlot)` words, then `onSelect`.
  - Used from our Bag (`ItemUse.isUsableTeachyTv`): ours leaves (`ui.leave`) and opens it with
    `onClose = m.reopen` (our Bag again).
- Tests: `tests/menus_test.lua` (the mailbox's onChoose, the Pyramid's bag on Emerald, the Pokédude plans, the
  TM Case and Bag lessons with Teachy TV's state set by hand). Drivers in the scratchpad: `teachy_driver.lua`
  (from our Bag, the lessons, the TV off), `teachy2_driver.lua` / `teachy3_driver.lua` (the TM Case, catching
  and status lessons watched; A through the Poké Dude's words).

### Item pictures on Ruby / Sapphire

Ruby / Sapphire have no item pictures (their own Bag shows none; Emerald brought the icon sheet), so main.lua's
`itemIcon` returns false there and the Bag view draws its own stand-in (`itemArt`: a Poké Ball for the Balls
pocket, a disc in the move's type colour for a TM, a Berry, else a tile with the item's initial); the party
cards' held item is a small mark (`heldMark`, blue for mail). `itemIcon` returns true when it drew.

### Phase 5: the Bag's other places

- `Mn.openBag` takes `location` berry_tree / blender (with `onChoose`: `RseBag.chooseBerry`, Berry Crush's
  pouch), itempc (the game's PC's deposit: `pc_menu.lua`, `rse/player_pc.lua`) and shop (the game's
  `shop_menu.lua` / `rse/shop_menu.lua`: seen only with the real shops off). Still the game's: "party" (the
  game's party's GIVE), "choose_toss" (the Pyramid's own bag), `onChoose` without a place, `pocketIdx`.
  `opts.pocket` "BERRIES" / "TM_HM" are the profiles' BERRY_POUCH / TM_CASE.
- The Bag (`src/apps/bag.lua`): a berry tree's and the Blender's show the Berries only; a berry tree's A
  chooses (B: none, `onChoose(0)`), the Blender's menu CONFIRM / CHECK TAG / CANCEL (B refused); the item
  PC's A asks how many (`Bg.deposit`: `Storage.addPcItem`, the game's words, then the Bag's count); a shop's
  A asks how many with the total (`Bg.sellPrice` / `Bg.sell`: half the price, the profile's `shopMenu`'s
  `box` / `saleMoney` on Ruby / Sapphire, the quest log). `bagClosed`: a chosen Berry is `onClose()` then
  `onChoose(id | 0)` (as `choose_done`). The Bag state answers Ruby / Sapphire's skin as the game's bag would
  (`B._battle`, `B._location`, `B._session`, `B.currentPocket()`): its `actionsForPocket` reads them.
  Driver: the scratchpad's `places_driver.lua`.

### Phase 4: choosing and the Move Tutor

- `Mn.openParty` takes "choose" (the scripts' `chooseMon` adapter: the Day Care, trades; Ruby / Sapphire's
  Day Care is its own module, `nativeModule`), "choose_multi" (`count`, `eligible` function / 0-based list,
  `validateChosen`, `chooseFullMessage`, `immediateChooseCancel`) and "move_tutor" (`tutor`, `autoSlot`). Still
  the game's: `onChoose` / `fadeIn` (the mailbox). Answers: "choose" closes with A as the battle's switch does
  (`onClose`, then `onSelect(slot, mon)`); "choose_multi" sets `PartyMenu._chooseOrder` before `onClose` (the
  adapter reads `PartyMenu.chosenOrder()` there), then `onSelect(list)` / `onSelect(nil)` on a cancel (yes / no
  `gText_CancelBattle` unless `immediateChooseCancel`); "move_tutor" sets `PartyMenu._tutorResult` before
  `onClose` (`natives_moveteach` reads it). `PartyMenu.showMessage` / `showYesNo` while ours is up go to our
  bubble (`W.say` / `W.ask`): the Frontier opens the menu again with a message.
- The window: `Pt.eligible`, `Pt.multiActions` (ENTER / NO ENTRY, SUMMARY, CANCEL), `Pt.fullText` (the caller's
  or the game's "no more than"), `Pt.tutor` (as `try_tutor_selected_mon`: can't / knows / teach / LearnMove
  with the summary to forget), `Pt.tutorTag`. The team's place on each card (`card.orderN`, a numbered badge),
  Confirm in the top bar with "n/max" (START or Down past the last card focuses it). Driver: the scratchpad's
  `choose_driver.lua`.

### Phase 3: the Bag

- **The takeover** (`src/menus.lua`): `src.ui.game3.bag_menu` wrapped once per process (`BagMenu.__woobOs`:
  `show`, `isOpen`, `close`, `handleInput`, `draw`, `showMessage`), and `Screens.handleInput` / `Screens.draw`
  for "bag" (`Screens.__woobOs`; a battle calls those, through Emerald's / Ruby and Sapphire's skins). Ours
  (`Mn.openBag`) for no `location` (START) and a battle with `onBattleUse`; the game's for `location`
  shop / itempc / berry_tree / blender / party (the game's own party's GIVE), `onChoose`, `pocketIdx` (Teachy
  TV), a battle without `onBattleUse` (the Pokédude) or a link / Pokédude battle, link rooms, Teachy TV open.
  A show while ours is up (Teachy TV's way back) is ours already. Answers: a battle's use
  `onBattleUse(id, slot, moveSlot, usedInMenu)` without `onClose` (as `BagMenu.battleUse`); closed,
  `onClose()` then in battle `onBattleUse(nil)` (as `BagMenu.close`); leaving for the field `onClose()` then
  `ctx.menu.after`; `{ classic }` reopens the game's own bag (`w.orig.show`; Ruby / Sapphire's mail GIVE).
  While ours is up `BagMenu.open` is true, so `ItemUse.setUpOnFieldCallback` keeps Repel's / Escape Rope's
  callback until ours has closed (`runOnFieldCallback` in the leave); `BagMenu.showMessage` goes to our
  bubble (`W.say`).
- **Text aliases**: each profile's `ui.textAliases` (Emerald's `gText_Var1CantBeHeld` for
  `gText_ItemCantBeHeld`, Ruby / Sapphire's) are set in `RomText.overrides` while any modern menu is open
  (`Mn.aliases`), as the game's skins set them around their input; TOSS picks each family's own keys.
- **The rules** (`src/bag_rules.lua`, Bg, `env.bagRules`): pockets from `Inv.pockets` (the profile's order,
  FRLG's containers while they hold something), rows from `Inv.bagRows` with `registered` and a TM's
  `Bx.moveRecord` (`Pokemon.moveFromTmItem`; the name "TM01 Focus Punch", the type `type.<id>`), actions as
  the game's bag's `actions_for_pocket` (Ruby / Sapphire's skin `actionsForPocket`), USE in the field (as
  `bag_menu.lua`'s: `needsPartyTarget` -> the party, `useField`'s kinds vs_seeker / itemfinder / escape /
  on_field / bike / rod / black_white_flute / text), USE in battle (`needsPartySelect` -> the party in
  "battleUse": `BattleItems.canUseOn` / `use`, the HP bar, the words, then the battle's answer; a stat
  booster's 7-frame delay; a Ball refused with the party and boxes full; else `onBattleUse(id)`), GIVE
  (`canGive`, no party, to the party), SET (`registeredItem`; Ruby / Sapphire numeric / 0), CHECK TAG
  (the game's berry tag screen), TOSS, moving within a pocket (`Bg.canMove` as `can_move_items`), sorting one
  (START or the Sort button by Close, `A.SORT`: `Bg.sort` -> `Inv.sortPocket` by name / by item number, as the PC's
  Items; `Bg.canSort`: out of battle, nothing being chosen, never the Pyramid's or a pocket the game keeps in
  order; `rows.sortable` worked out with the rows; a "Sorted by ..." capsule, `B.toast`).
  `Bg.battleParty` is `PartyView.live` in `PartyMenu.battleOrder`.
- **The window** (`src/apps/menus.lua`): pages over pages. `kind = "bag"`: the Bag (`src/apps/bag.lua` Bc:
  views list / menu / qty / move, prompts the party's (`Pc.promptInput` / `promptTap`, drawn by the party
  view's `drawPrompt`), `B.wait` for delays; `src/apps/bag_view.lua`: tabs with a sliding thumb, the item's
  card, the list with a gliding highlight, the menu by its row, the how-many sheet). The Bag's
  `ui.party(mode, item)` opens the party over it (`st.inner`; "battleUse" with `Bg.battleParty`); the party
  done goes back to the Bag, or closes everything with a battle answer or a leave. The party's GIVE opens
  the Bag over it with `location = "party"` (`st.innerBag`): A gives at once (`Pc.giveFromBag` with
  `Bg.giveSource`, the party menu's quest-log words).
- **Tests**: `tests/menus_test.lua` phase 3 (START: pockets, a Potion through the party over the Bag, TOSS
  with how many, GIVE, SELECT to move; a battle's Ball (onBattleUse, no onClose), B (onClose then nil),
  `BagMenu.close()`; the party's GIVE through our Bag; the game's own for its other callers; garbage, 130%,
  narrow). In-game: the scratchpad's `bag_driver.lua` (START, every pocket, a Potion, TOSS, the party's GIVE,
  a battle's Potion on the lead and a Poké Ball; the battle's command cursor: tap until the Bag opens).

### Phase 2: the party menu

- **The takeover** (`src/menus.lua`): `src.ui.game3.party_menu` wrapped once per process
  (`PartyMenu.__woobOs`: `show`, `isOpen`, `close`, `handleInput`, `update`, `draw`, `reloadSprites`).
  Ours (`Mn.openParty`) for `mode` nil / "list" (START), "battle_switch" / "battle_faint" (singles and
  doubles), "use" without `onSelect` / `battle` (an item from the game's bag, TM Case, Berry Pouch in the
  field) and "give". The game's for "choose" / "choose_multi" / "move_tutor", `onChoose`, `fadeIn` (the
  mailbox), `nativePartyLayout`, `minigameEligible`, a `multi` table with allies, the Pokédude
  (`Battle._st.pokedude`), Oak's first battle (`Oak.pending(BattleUi._st, Oak.FLAG_PARTY_MENU)`), link
  rooms / the Union Room / link battles, the Battle Pike, Ruby / Sapphire's mail given (their
  `beginGiveMail`), and the bag's battle use (it drives `PartyMenu.showMessage` / `mode` / `startHpAnim`
  itself: until the Bag is ours). A battle's order is the game's (`PartyMenu.battleOrder(st)`, or
  `opts.battleOrder`): ours shows that order and hands `validate` / `onSelect` the real slots. While ours is
  up: `PartyMenu.open / cursor / mode / _party / _overlay / _session / _bag / _item / _order / _battle` set
  (scripts and other screens read them). Closed: `PartyMenu.cursor` = ours, `onClose()`, then
  `onSelect(slot, mon)` when one was chosen, then `ctx.menu.after` (a field move). `SummaryMenu.isOpen` is
  ours only while the summary is (`cur.kind`), so the battle's `party_menu_input` reaches the party's input.
- **A battle beside a partner** (Emerald's Steven, `Story.doStevenBattle`; the Battle Tower's multi battles
  with a partner, `Tower` with `partner` / `playerHalf`): not a "multi" battle to the engine (`st.multi` is only
  ever a link's), so the party is ours. The partner's Pokémon follow the player's in the party
  (`st.playerHalf`); `Pt.ally(c, i)` (the real slot past it -> the partner's name from `st.partner.name`, titled,
  else "party.partner") puts `card.ally` on the card: the view fades it while it isn't chosen and chips the name
  in the row's corner over the HP; `Pt.battleActions` leaves out SHIFT / SEND OUT for it (the game's `validate`
  still says "can't switch with an ally" if one comes through). Items in battle stay as the engine has them
  (no rule against a partner's). Driver: scratchpad `steven_driver.lua` (emerald).
- **Other mods' rows** (QoL Comp / QoL Toggles / Project Highlander: Rename, Relearn, field moves a Pokémon doesn't
  know): both families ask the engine's `ui.party.submenu` hook as the game's menus do, `(game, items, mon, ctx)`,
  outside a battle. Gen 3 (`src/party.lua` `hooked`): the game's actions by `action`, field moves by `move` or the
  version's field-move label, rows with their own `onSelect`; anything else keeps ours. The Game Boy games
  (`src/gb/party.lua`): the items carry Gold's ids (`STATS`, `CANCEL`, the field moves with `fieldMove = true`), which
  mods place theirs by; back, ours by `action` / `id`, a row with `onSelect`, a field move this game's menu has
  (`move`, Gold's `{ id, fieldMove }`, Red's `{ action = "cut" }`). A mod's row runs as `onSelect(mon, game)` (the
  engine's order: on the Game Boy games it was the other way round until 2026-11-30 and did nothing); its label in
  capitals is written as ours. The window marks `P.hookRan` and reads the cards again on the next tick, and again
  after any gap in its ticks (a game screen was over it: a naming screen, the Move Relearner). Their own screens
  open over ours: Gen 3's NICKNAME naming is our keyboard scene, the Relearner the game's; Gen 2's `renameMon` our
  keyboard, Gen 1's `NamingScreen` the game's. Tests: menus_test / gb_test stub `Runtime.call`; in-game, scratchpad
  `qolmods_driver.lua` with the mods copied into gen1recomp/mods for the run (`mods_run.sh <game> <tag>
  qolmods_driver.lua qol_comp kanto_contests`; Red needs `woob_os` too), removed after.
- **A game screen over ours** (the bag for GIVE, the mail reader, the evolution scene, the game's summary
  for an evolution's move): `Sh.frame` doesn't draw a modern menu while its layer isn't the stack's top;
  the stack gives that screen the input. GIVE opens the game's bag with `location = "party"`; its GIVE
  calls `PartyMenu.show(mode "give")` again: `Mn.openParty` hands that to the window
  (`W.giveFromBag(item, source, onClose)`) after closing the bag without its own `onClose`.
- **The rules** (`src/party.lua`, Pt, `env.party`): the game's party menu's own, through the engine:
  the menu's rows (SUMMARY, field moves from FireRed / LeafGreen's twelve or Emerald's manifest, SWITCH,
  ITEM / MAIL, CANCEL; Ruby / Sapphire's `buildActions` / `submenuActions`; another mod's rows through the
  `ui.party.submenu` hook), field moves (`FieldMoves.fromMenu` on what the player faces, then
  `Field.executeFieldMove` after closing; Fly sets `PartyMenu._flyReturn`; Teleport / Dig ask with the place's
  name; Softboiled / Milk Drink `softboiledTransfer`), held items (`ItemUse.checkGive / giveHeld / switchHeld /
  takeFromMon`, mail to the PC's mailbox, Ruby / Sapphire's `takeItem / takeMail / readMail` through a
  stand-in party menu), an item used (`checkTmPreflight` + `LearnMove.begin`, the Rare Candy's level /
  `applyStats` / `LearnMove.beginQueue` / `Evolution.levelTarget`, a stone's `Evolution.itemTarget`,
  `ItemUse.useField` with a PP item's move). Words: the game's ROM text (`Pt.pages`: pages split, codes out).
  It speaks to the window through `ui` (say / ask / pick / hp / stats / forget / back / close / leave / refresh).
- **The window**: `src/apps/menus.lua` with `ctx.menu.kind == "party"` (`W.giveFromBag`, `W.forget`);
  `src/apps/party.lua` (Pc: views pick / menu / switch / softboiled / summary, a prompt over them, an HP
  bar's fill `P.anim`, `Pc.tick` once a frame from the draw: the fill's end, `LearnMove.pump`); the summary
  inside is `summary_ctl`'s (forgetting a move: `ui.forget`). `src/apps/party_view.lua`: the lead's big card
  and five rows (wide), six rows (narrow, < 190 units); the backdrop lit by the chosen one's types; the menu
  by its card; the words in a bubble along the foot, typed out by uncovering each line (no substrings);
  `env.forgetMon(mon)` (main.lua) drops a Pokémon's kept icon and picture after a change.
- **Tests**: `tests/menus_test.lua` phase 2 (START: cards, menu, summary inside, SWITCH, TAKE, a field move;
  a battle's SHIFT with validate / order / onClose then onSelect, a forced send-out, `PartyMenu.close()`; a
  Potion's fill and words, a TM's tags, a Rare Candy's stats; GIVE; the game's own for its other callers).
  Ruby / Sapphire headless have neither their fonts (the test stands their text boxes in) nor their menu
  pack (no field moves there). In-game: the scratchpad's `party_driver.lua` (START, the menu, the summary,
  SWITCH, TAKE, GIVE through the game's bag, a Potion, a Rare Candy, a battle's SHIFT).

## The dialogue boxes (2026-12-29)

Option `dialogueBoxes` (off; under Modern UI), Gen 3, in the field. `src/dialogue.lua` (Dg, `X._test.dialogue`),
its drawing `src/apps/dialogue_view.lua` (answers on an instance of the battle panel's view), looks
`src/dialogue_looks.lua`, scenes `src/dialogue_shaders.lua` (one shader a scene, the box's frame in the same pass).
Test `tests/dialogue_test.lua`.

**Only the drawing is ours.** `Dg.wrap` wraps `UiPass.drawUi` (to know whose call it is) and the `draw` of Message,
Choice, the script list menu, MoneyBox, CoinsBox, BerryPowderBox and ElevatorWindow; never `show`, `update` or input.
A stand-in notes "the game would draw this now" and the shell's render.hud draws what was noted (`Dg.frame`), under every
window of ours. So a box that's open but hidden is never shown.

**The game's own box is drawn instead** when: the option or Modern Menus is off; OmniUI's overlay is on; a battle, a
battle's transition, the naming screen, the Seagallop, Help or the barn-door wipe is up; a screen or scene calls the
draw itself (the egg, the evolution: a `hideBelow` layer on top); the frame is braille / battle / voiceover, or Ruby /
Sapphire's auto-scroll; the text has pen codes or glyphs `letters` can't read (the whole message, not one page); our
frame hasn't run for `PASSES` of the game's; or anything of ours failed once (`failed`, for the session). The stand-ins
never throw: ui_pass calls `Message.draw()` bare.

**Letters** are counted as `FrlgFont.countChars` does (a line's end is one), so `Message._revealed` shows the same ones.
A name before the words ("ARCHIE: ...") goes on the plate and is taken off the count. One text size a message, by its
widest line on any page.

**Whose words**: the running script's selected person: the `trainerbattle` in their own script (class -> `L.CLASS`; Gym
Leaders and the Elite Four by their trainer's constant, else their team's commonest type), else their sprite (`L.GFX`).
Two trainers at once: `TrainerSight._pair`. A cutscene with no selected person: somebody near with a sprite of their own
whose cart name is the one spoken. Item messages (`std:0`, `1`, `7`-`9`) carry no name. Never from a name alone.
A message that names its speaker is known by its address in the cart first: `src/dialogue_who.lua`, per game, the look's
key, `"name"` (somebody with no look of their own) or `"none"` (an "IN BAG:" that is nobody). Made by
`tools/build_speakers.lua` from the cart's scripts (`<game> > <dir>/<game>.txt` for each, then `join <dir>`). Only a
message not in the table (another mod's) goes by the name spoken.
The cart names a person once and not again after "RED received the POKéDEX." (Oak's parcel, Birch's lab, Sootopolis), so
a message with no name can be marked `"on"`: whoever was named last in the running script (`last` in src/dialogue.lua,
name and look; dropped when the script ends and on `save.loaded`). build_speakers.lua finds them by walking every script
with a name already said; its `SKIP` (system messages, narration) and `ELSE` (somebody else, unnamed: a Grunt) are read
through by hand, by address -- a message not in the table never takes a name from the one before. `"a+b"`: two people in
one message, a page each (Wally, then Dad). `"name"` also drops a rival's / Leader's look the script began with.

**Languages and translation mods.** The words are the ones the game would draw, translated already. A name before them is
told by letters, in any alphabet (`spoken`: accented capitals, "MAMAN : ", a full-width colon, kana / hangul of 8 at
most); a translation written "Archie: ..." keeps the name in the words. A trainer's class and name go through the engine's
Strings catalogue, then the class's `gTrainerClassNames` override (`inWords`); looks go by ids whatever the names say,
cutscenes by the message's address; only another mod's message needs the name as the words have it (else the plain box).
Yes / No asked as a list is known by the list's number (`YES_NO`; Ruby / Sapphire have none). Kept names are let go on `save.loaded` (`Dg.forget`). A
letter none of our fonts has (`Tf.has`: Inter, then the engine's PlainPixel; much of Chinese) leaves the message or the
answers to the game's box, whose font a translation can bring. A line too long to stay clear of the type symbol dims it (`tx.over`). See it in eight alphabets: scratchpad
`lang_driver.lua`.

**Taps** set the game's own cursor and press A. Left to the game: battles, the Day Care's list, the Battle Frontier's
exchange counters (Emerald's scrolling lists 3 to 6, 9 and 10: `SCROLLS` has the others).

**Lists.** Up to `KEYS` (4) answers without a price are keys; more, or any with a price, are rows on the counter
(`src/apps/counter_view.lua`, `deps.counter` of the view: Gen 3 only, the others keep keys and boxes).
- `priced` splits "FRESH WATER ₽200" in name and price (`M.tails`); rows that don't all have one but the way out are no
  goods and are joined again. Its thousands are grouped. `M.dear` marks what the player can't pay.
- `src/goods.lua`: `Gs.of(game, list, id, rows)` says what each row is, for the picture, the words and the number in the
  Bag. A list is known by its number, how many rows it has and their prices, never by its words: another mod's list, or a
  cart's list a mod changed, has no goods and is plain rows.
- The list scrolls on its own (`M.scroll`), starting where the game's stands, and the game's cursor follows the choice, so
  the rows past the game's window can be reached. A drag moves it after `SLOP`, the arrows by a page less a row, and turning the
  phone keeps the chosen row in view. A first touch on goods chooses, the next takes; the way out goes at once.
- The cross presses B (`Dg.tap("b")`) and is there only when the game takes a B (`M.leave`).
- On its side: a card beside the rows, 7 at most. Upright: 5 rows at the right edge with the words under them, never the
  whole width (the owner: the place has to stay in view). The money, coins or powder box sits on its top edge
  (`Cv.purse`, `M.purse`); a second one stands over it upright.

**HeartGold / SoulSilver** (`src/gen4/dialogue.lua`, the same page, looks and scenes):

- The field's state is plain fields of the game (`dialog`, `textTime`, `pages`, `prompt`, `no`, `list`, `toast`,
  `showMoney` ...), and one function draws it: `Hud.draw`. `impl.draw` reads them (`take`), then lets it draw with its list
  and money put out of its sight and `Hud.message / yesNo / arrow / focusIndicator` doing nothing (`inPass`), so the place's
  name, the arrows, the caller's strip and its fades stay the game's. Everything put aside is given back, an error or not.
- `textTime` counts bytes, its colour marks (`\4` and a digit) left out: each letter keeps the count it's shown at (`tx.at`).
- Whose words: `Script.message` is wrapped to note each text's bank and number, `Game4.say` which text is said. The cart's
  own text at that address (`original`: read past `cart.words`, where translations go) begins with its speaker, "Falkner: ":
  `NAME` gives the look, `"name"` for people in the plain box. A name put in ("{1}: ") is the rival's when the value is
  `player.rivalName`. Nobody named: the person talked to, by their trainer's class (`CLASS`) or sprite (`SPRITE`), or the
  one they were named as earlier in the same script (`talk`; only one name so far, the same map's words, not a line that
  begins with a name put in: "X received ..."). The numbers were found by walking every map's scripts in the cart.
  The cart leaves some people out: Mom and Mr. Pokémon are never named, others only on a scene's first line.
  `src/gen4/dialogue_who.lua` has them: `PEOPLE` by the message's bank (everything in it is theirs) and `SAID` by bank and
  number, found by walking the scripts.
- **A line carried over.** The cart's pages repeat the last line of the one before as their first. `Gd.rolls(text, font)`
  (`src/gen4/data.lua`) says which pages do, and from which byte the page is new: `textTime` starts there, so the line is
  there already and only what's new is typed. The New Game speech does the same on `Intro.shown` (`goOn`). Both views slide
  the line up (`ROLL`, 0.15 s), on every game.
- Left to the game: both screens shown (the answers are buttons below), its menus' own words, a letter no font has. Ask
  `H.both(g)` (`src/gen4/host.lua`), never `g.dualScreen`: Kanto Gear sets that one for the length of each call it makes
  into the game (its `withLower`), and ours would stand aside for the very press it hands on.
- 0.22 KB a frame while it types. Tests: `tests/gen4_dialogue_test.lua`.

### The battle UI (the option `battleUi`, off by default)

`src/battleui.lua` (Bu, `X._test.battleUi`), its page `src/apps/battleui_view.lua`, effects `src/battleui_shaders.lua`.
Gen 3. Only the drawing is ours: the game's turns, timing, cursors and buttons are untouched.

Papermon's Battle Scenes (`papermon_battles`; FireRed, LeafGreen, Crystal, single battles) draws its own boxes and menus:
ours stand aside for a battle it has. Its claim is a no to `battle.status_hud_visible`; `Bu.hud` hears the hook's last
word (priority 1100, outside its 1000); on Crystal the game's own `drawEnemyHud` isn't reached while it has the battle. Told the boxes are hidden, it leaves its
scene out: on Crystal with it there our no goes only to `drawEnemyHud` / `drawPlayerHud`, not to whoever else asks.

- **Its sounds** (`src/battle_sounds.lua`): the game's one select sound (`playSe(SE_SELECT)`; `Press_AB` /
  `Sfx_ReadText2` on the Game Boy games) is swapped by the button pressed while `Bu.menuUp()` (or the touch panel's) says
  a menu of ours is asking. The Game Boy games step a cursor in silence: `Bs.moved()` from the box's own draw.
- **A thrown ball** is in the picture, under our boxes: `ballPast` clears the foe's box while it flies past (it can't
  be drawn again over it: WoobleView's scene and the 3D ones put it elsewhere).
- **Effectiveness**: `deps.eff` says "off" when WoobleDex is there with `type_hints` off (`SC.moveHints`).
- **Noted, then drawn.** `Bu.wrap` stands in for `Ui.draw` / `drawMenuFrames` / `voiceoverDim`, `Healthbox.draw`,
  `BattleChrome.drawPanel` / `drawPartyBar`, `Anim.tweenHp` and the message's, choice's and stats window's draws. Each notes
  what the game would have drawn; the shell's `Sh.frame` draws it (`Bu.frame`) at the window's own pixels. More than
  `PASSES` draws of the game with no frame of ours: the game's own again. While the game would draw its menu, `Ui._mode`
  holds a token (so it draws none), given back right after; `putBack` runs on every way out.
- **A failure of ours** puts the game's own boxes back for the session (`failed`).
- **Where.** WoobleView's `uiMap()`, else `Renderer:frameRects()`. With WoobleView's bands the foe's box goes up, but never
  so far that its marks leave the window (`MARKS`). Without it the picture stops at y 112 and `V.ground` fills under it;
  the panel is 42 tall from 112.8, so a back sprite's cut never shows.
- **The opening curtain** (`stage.win0`). The game's black bars are under ours, so `curtain` draws the lower one again over
  the text box; WoobleView's Fill Screen puts them elsewhere and says where (`uiMap().winBottom` while `winSerial ==
  serial`). Without WoobleView boxes sliding in are cut at the picture's sides.
- **Buttons.** The touch panel's keys (`keys.button`) on a dark board: asleep in a deep shade, the one the game's cursor is
  on in full colour, bigger, the board's frame going to its colour. 1..4 in the game's own 2 x 2 order.
- **Hits.** `battle.damage_dealt` keeps each hit's type and effectiveness; `tweenHp` picks the one with the same amount as
  the bar starts moving, so it shows when the game shows it.
- **A hit's weight** (`V.weigh`: the share of HP it took, its effectiveness, a critical one; 0..1) sets how long it shows,
  the shake, the burst's and the number's size, and how fast the bar goes (`V.fallen`: a blow's drops, the `SLOW` types'
  and a condition's runs down). Gen 3's bar takes `h.fall` seconds of ours, as the engine's drains all look alike, and may
  settle a moment after the game's; the Game Boy games' falls the same way (below, "On the flash").
- **Its burst and the quake** (`V.weigh`): `h.big`, the type's effect, goes by the share of its HP taken alone (0.4 for a
  scratch, about 1.8 for all of it; a little more when critical). `h.quake`: super effective or critical, the box shakes
  however little it took, harder for both or for 4x, from the hit's sound (it plays with the flash) for as long as that
  is loud (`V.LOUD`, measured per generation).
- **HP back, a condition gone**: `V.mend(m, n)` keeps how much for the "+N" and the crosses' size. `V.watch(m, mon, battle,
  t)`, once a read, sees a condition go (`m.cure` 0..1, `m.cureOf` which): only for the same Pokémon in the same battle with
  HP left, so a switch, a faint or a Pokémon Center between battles shows nothing. `CURES` has each one's scene
  (`cure_freeze / burn / sleep / clear`), drawn over the condition's own, which goes under it. When: as the game takes its
  icon off (Gen 3 after the move's words).
- **Black specks on Android**: `over` leaves out anything under 0.004. A phone's 16-bit floats divide by next to nothing there
  (NaN, drawn black); look at a new effect with `LOVE_GRAPHICS_USE_OPENGLES=1`, a desktop's own mode doesn't show it.
- **On the flash** (`takeFlash`): the games blink the Pokémon with the hit's sound and move its bar only after that (32
  frames on Gen 3, up to 60 on Gen 1, the hit's animation on Gen 2). The hit lands at the blink instead: Gen 3 wraps
  `Anim.blinkMon` and reads the `hp` step that follows (`AnimSeq._steps`), Gen 1 `applyHitFx` and its queued drain, Gen 2
  `playHitSound` and the queued damage. `h.early` until the game's bar starts, which is then the same hit; ours stays down,
  its trailing end (`m.ghost`) going with the game's. A bar that never comes is given up after `LOST` seconds.
- **A level's stats** (`V.stats(m, L, t)`): rows { label, n, plus, c } (`c` a key of its `STAT` colours, the third in each
  `GROW` row) and `lv` on the plate; they come in anew when the box opens or turns its page.
- **Fainted** (`V.leave`): a box shown last frame, no longer drawn by the game and at no HP, is painted once into a canvas
  and leaves: `V.exit` shatters it after a critical, super effective or one-hit knockout, sinks it when no move did it, else
  pops it. Another Pokémon in its place, or the battle over: gone at once (`V.forget`).
- **The owner's other mods.** Drawing none of the game's boxes means theirs aren't drawn on them either, so their data is
  read: WoobleDex `exports.battleHud` (`types`, `mark`, `chips`, `zPower`), Galar Rising `exports.dynamaxShown`,
  WoobleView `claimBattleText` / `boxDrop`. Each is optional. OmniUI on: ours stands down.
- **The Back key** (id 9, `ask.back` its word, `backKey` in the view): left of the moves and, on Gen 3, of a double
  battle's second commands. `deps.back()` is `Tk.back` (`src/touchkeep.lua`): nil with a controller or, off a phone, a
  keyboard (a phone's Back gesture counts as a key, so there only a controller does). Gen 1 to 3 also leave it out while the
  engine's pad shows its B; the DS games pass `always`. The engine puts its whole pad away where one button would touch a
  DS game's picture (`TouchControls:shown`), which a camera cutout is enough for: no B on the screen then, the pad
  `visible` all the same. It presses the game's own B, so Mimic's list on Gen 1, which B doesn't leave, has none.
- **Whom a move is for**: a page of its own (`m.kind == "target"`, `aims` in the view), one reader per engine for it and the
  upright panel. `m.targets[1..cols * 2]`, the foes' row first, as they stand: `{ n, sp, on, foe, k, word }` (`on`: may be
  picked; `k` / `word`: how well the move does) plus `id` (Gen 3), `place` / `box` (Gen 4) or `pick` / `mon` (Gen 5);
  `m.cols` 3 in a triple battle; `m.whole`: a move for all of them, every key it reaches lit. Gen 3's is `Bp.aims` in
  battlepad.lua (`Bp.SPOT`: key to battler), and `Ui.handleInput` is wrapped so the directions go as the keys stand
  (`Bp.aimTo`). A tap on a Pokémon's box picks it too (`m.rect`, the box's place in the window); a key or a box of one that
  can't be picked does nothing.
- **What a move is, on its key**: `v.class` (0 physical, 1 special, 2 status), `v.power`, `v.acc`, put in words by
  `V.tell(v, class, power, accuracy)` (in `battlepad_view.lua`, the page's `V.tell` is the same) where the moves are read,
  and drawn by `V.facts`: in columns at the end of the PP line on the page, one after another under the name on the upright
  panel. What doesn't fit goes, accuracy first, then power; on the page the room is worked out once for the four, so they
  all show the same. A dash: a power that changes each time, a move that can't miss. The class is what the battle uses: the
  move's own on Gen 4 and 5; on Gen 1 to 3 its type's (Gen 1's `move.category` first), or WoobleDex's
  `exports.moveCategory(move, battle)` with Move Split on. A power-up's move (`Gm.card`: Z-Power picked, Dynamax picked or
  running; on the DS games a name from `deps.power.move`) says nothing: its strength isn't its base move's, and Gen 3's Max
  Moves carry a stand-in. Marks: `src/class_mark.lua` (`Wd.mark`), painted once a size, seven dots across in the retro themes.
- **The match-up's plate** is at the end of the name's line; on keys under 84 units (others beside the moves) it's on the
  key's top edge, drawn after all four.
- **Our keys and the engine's pad**: `Sh.padWanted` is no while `Bu.menuUp()`, so "Show Touch Pad" stays off them.
- Tests: `tests/battleui_test.lua`.

**The Game Boy games** (`src/gb/battleui.lua`, the same page, effects and dialogue view):

- The engines ask `BattleState:statusHUDVisible` / `bottomUIVisible` before drawing their boxes. `Bu.wrap` wraps both on the
  class (once per process, `__woobOsBattleUi`, `impl` swapped per mod instance): the original is called, "it would draw" is
  noted, and false is answered while it's ours. Generation 1 also needs `drawBallRow`, `drawHUDs`, `holdPage` and the
  draws of `ChoiceBox`, `BattleState.StatBox`, `TextBox` and `MoveLearnMenu`, states of their own over the battle. Any other
  state over it: the game's, but a screen of WoobOS's (`H.mine`).
- **Under a screen of ours** growing in or going (`Sh.seeing()`), on every game, the shell still draws `Bu.frame`, so the
  game's old boxes never show through; once it covers the battle, `Bu.rest()` keeps the count of draws down.
- Everything shown is read from the battle in the shell's frame (`readOne` / `readTwo` / `readPanel`). A hit is told by the
  shown HP starting to fall; its type comes from `battle.damage_dealt`. A stamp may be a hair later than the frame's
  own clock: ages are clamped at 0, or the effect is dropped before it shows.
- `battle.move_grid_navigation` is answered true while it's ours: the moves are 2 x 2 in every layout.
- Layouts (`placeOf`): 160 and 304 wide, the extended HUD at the window's edges, WoobleView's `uiMap`. The foot (`V.ground`
  and the bar on it) begins where the back sprite is cut and goes on to the window's bottom (`place.bottom`; the picture's
  own on an upright phone), the bar's page scaled to fill it. The player's box always stays over that line; the
  extended HUD only moves the foe's to the window's top, and never while the battle runs.
- "met" in mod.save: the species battled, for the Limited match-ups.
- Tests: `tests/battleui_gb_test.lua [red|...|crystal]`, over the engines' own battles.

**HeartGold / SoulSilver** (`src/gen4/battleui.lua`, the same page, effects and dialogue view):

- The hooks `battle.status_hud_visible` / `battle.bottom_ui_visible` are the way in (`Bu.hide`): answered false while it's
  ours. On one screen the game swaps its field for the lower screen when you choose; told its foot is hidden it draws the
  field alone, so nothing has to be drawn twice. They never ask in a link battle, a recording or the lesson: the game's own.
- Wrapped on the engine's classes, once per process: `Battle.keypressed` (the cursor goes about our 2 x 2 keys, `MAP`; never
  to CANCEL; the game's two menu sounds swapped for ours), `LevelWindow.draw`, `Gauge.draw` (neither asks a hook) and
  `View.draw` (the field, not the game's panel, under a window of ours growing in: `deps.covered` = `Mn.covers`).
- The game's "field" menu, a button before its commands, is passed over in `readPanel`.
- A hit: `battle.anim.bars[mon]` holds each bar with its tick (`at`), `.earlier` the one before; `at - FLICKER` in
  `anim.flickers` is its flash, and there the hit lands. No flash (a poison): as the bar starts.
- A level up makes the Pokémon anew: the same `pid` is the same one, so its box doesn't start over.
- Both screens shown (`game.dualScreen`): the game's own.
- `maybe` asks once for a module this generation refuses (each refusal costs an error); `setting` reads the options four
  times a second. 0.23-0.29 KB a frame with both (1.2 before).
- Tests: `tests/gen4_battleui_test.lua`.

## The Pokémon Center

HeartGold / SoulSilver's probe is `src/gen4/pokecenter.lua`: `game.world.heal` (the engine's `field/Heal`), its `balls`, only
while its `machine` is prop 36 (the Hall of Fame's is 38). Test `tests/gen4_pokecenter_test.lua`; driver scratchpad `hg_heal.lua`.

Since 2026-12-26 the Pokémon Center is one thing: the healing machine's monitor, drawn over the field while the
game's own machine runs (the option `pokecenter`). The full-screen counter that came before it (2026-11-16: the
nurse's close-up, the lit room, the machine from above; `src/apps/pokecenter.lua`, its view, `src/lighting.lua`,
`src/nurse_art.lua`, `assets/nurse.png`) is gone, and with it every takeover of the nurse: nothing in a script
is caught, held or skipped, and what her script does besides talking (Pokérus, the Gold Card, the blackout
point, Prof. Elm's call) is simply the game's again.

- **The monitor** (`src/healmon.lua`, `env.pokecenter`, `X._test.pokecenter`): `Hm.draw(G, vp, clock)` is called
  every frame from the shell's `fieldDraw` (main.lua and src/gb/main.lua, after the GPS's arrow; only while none
  of our hosts is open), placed in the game's pixels with `K.place` as the field's banner is. `Hm.watch(t)` is
  its look at the machine: while idle it keeps the party as it stands (`snap`: six fixed records, a name made
  again only when the Pokémon in a slot changes); when the probe says the machine started it freezes that into
  `team` and comes on. The Game Boy games heal the party in the same step that starts their machine, and Gen 3's
  script heals after it: the party read the frame BEFORE is the team as it came in on every game, which is why
  no script hook is needed.
- **The probes** (`src/pokecenter.lua` Gen 3, `src/gb/pokecenter.lua` Game Boy): `active()`, `lit()` (balls on the
  machine so far), `party()`, `read(mon) -> hp, max, egg`, `name(mon)`. Gen 3: the engine's
  `src.core.game3.pokecenter_heal` (`isActive()`, `_fx.placed`). Red / Blue / Yellow: `game.overworld.healAnim`;
  Gold / Silver / Crystal: `game.world.healAnim` (not the Hall of Fame's, `hof`); `lit` on both. Where `lit`
  can't be read the rows light by the clock (`TIMING.ball`). Any machine lights it: Elm's lab's too.
- **Its timeline** (`Hm.TIMING`): the tube on (a line of light across, `line`, then open with a small overshoot,
  `open`), a row lit as its ball lands, the bars filling `wait` after the last ball (`fill` each, `step` apart,
  the numbers counting, a bright tip, a flash as each tops up), then `linger` after BOTH the machine is done and
  the bars are full, and off (`fold` to a line, `dot` to nothing). `cap` is the longest it stays whatever the
  machine says. It never blocks: the nurse's next words come up under it.
- **Its look** (the owner, 2026-12-26: on par with the rest of WoobOS, in the theme the player chose): made of
  the kit's own pieces, so the theme dresses it as it does every screen -- an aluminium body (`K.panel` "float"
  in the Retro themes), `K.backdrop` in the centre's pink and a clinic's teal (`BACK`; the pink is the screen's
  accent, the scissor it sets clips the screen as the tube opens), the centre's cross, its name on
  `K.titlePlate`, the machine's word on a capsule with a lamp (green with `K.shine` once all are healed), and a
  glass card a Pokémon as the party's are: its picture on a tile of its type's colour (`probe.type`, Boxes'
  `info(mon).types[1]`, asked once as the machine starts), its name, its heartbeat (`trace`: fainted a shallow
  grey one, to a fifth a small red one, to half yellow, above it strong and green), its numbers and bar. A card
  is an empty pane with a Poké Ball's mark turning (`K.ballMark`) until its own ball lands (`litAt`), then
  slides in with its health run up to what it had (`TIMING.load`); fainted: a red wash; topped up: a tick on
  its tile and a light crossing the card. Scan lines and a drifting band over it all (`tube`). Colours meant as
  they are (a bar, a type's tile, the tick) go under `K.themeHold`. No table, closure or string is made in the
  draw (the numbers through `K.textCache`).
- **With a 3D field** (checked in the game 2026-12-26, each in a game folder of its own -- scratchpad `sbx.sh`,
  `heal3d_driver.lua`): Papermon on FireRed and SuperVoxel69 on Emerald both draw their 3D room under it. A
  driver's frames skip `core.update`, where SuperVoxel69 builds its cache: the driver steps its exported
  `lib.full.step(game)` and waits for its own status to say `3d`, or the shots are its flat fallback.
- **Where it sits** (the owner, 2026-12-26): a window at least as wide as tall gets it upright in the window's
  right third, one Pokémon a row (rows as tall as the room above the words' box allows, 12 to 17), the player and
  the nurse in view beside it; a taller window gets the wide screen, two across as the machine's tray holds them,
  above the picture in the window's empty part (into the picture's top where that part is short; over the
  field's middle where there's none). `st.upright`.
- **Tests**: `tests/pokecenter_test.lua` (Gen 3: the cart's own scripts never heal before the machine in its
  list; the engine's machine stood in for by setting `pokecenter_heal._fx`), gb_test's section (a stand-in
  `healAnim`, the party healed in the same step). Preview without the engine: scratchpad `hmshot/`. In the
  game: scratchpad `heal3_driver.lua` (Gen 3) and `healgb_driver.lua` (crystal; red needs WoobOS switched on
  for it) under `run_drv_shared.sh`.

## Red / Blue / Yellow's Fly and TOWN MAP (2026-12-07)

The engine's `src/ui/TownMap.lua` is the one screen behind FLY (the party menu's, ours in `src/gb/party.lua`,
and any mod's: `Screens.push(game, "TownMap", { fly = true, onFly = function(mapId) ... end })`), the Bag's TOWN
MAP and the houses' wall maps (no opts), and the Pokédex's AREA (`nestSpecies`). `src/gb/host.lua`
`townMapScreen` registers "TownMap" on Gen 1 (`H.install`): a carrier (`gearCarrierUpdate`, as Gen 2's
Pokégear) opening `Sh.openMapScreen` in "fly" or "town" mode; a pick pops the carrier, then `onFly(mapId)`, as
the game's screen pops itself before its callback; B pops it; `nestSpecies`, the desktop option off, Settings'
`map3d` off (`deps.map3dOn`, passed by `src/gb/main.lua` since this: Gen 2's Pokégear honours it too) or a
failure: the game's own (`fallback = townMapBuiltin`).

`src/gb/map3d.lua`: `flyPoints` on Gen 1 is the game's own list (`buildFlyList`: `field.flyOrder`, `save.visited`,
`field.flyWarps`, `Map.isFlyTown`: towns and Indigo Plateau, not Route 4's / Route 10's Pokémon Centers), the
spawn the map's id (`M.pickArgs` hands it back). `flyCheck1`: the overworld's `partyKnows("FLY")` (the Thunder
Badge, or a mod's `fieldmove.eligibility`), "badge" when one knows it without the badge, "mon", then
`Map.isOutside` ("indoors"). `M.flyTo` on Gen 1 pops what's over the overworld (the START menu the WoobPad came
from) and calls its `flyTo(mapId)`: the flight runs in the overworld's own update.

- **Checks:** gb_test (Gen 1: the list, the reasons, the flight under a START menu, the carrier's pick / B / town
  mode / AREA / the switch off, with a stand-in for the game's TownMap: it loads a picture). In the game:
  scratchpad `fly1_driver.lua` (`mods_run.sh red <tag> fly1_driver.lua woob_os`).

## The UI's scale

Options `uiScale` and `phoneScale` (small / normal / large; `K.setScale`, both mains' `applyTextSize`, at once on
`mod.options_changed`). `K.frame` makes a page shorter or narrower by the factor, so everything on it is bigger:
`MV.SCALES` (0.87 / 1.16) for any screen, `MV.PHONE_SCALES` (0.9 / 1.08) for a tall one or a phone on its side by touch.
Only pages with `phone = true`: the PC, WoobPad, the full-screen host -- not the Kanto Gear's, nor the panels over the
game (battle, START, dialogue), sized by its picture. A battle's health boxes have room to go either way: `K.panelScale(vp)`
(the factor by the window's shape) times their own, each still in its corner -- on the DS and Game Boy games through
their page (`kb`), on the GBA ones in `ontoBox`, a double's pair kept as far apart as its boxes are big (`PAIR`). On the
Game Boy games' 160 wide picture it stops where ours would cover our own Pokémon. Never past `minWidth` nor `page.least` (the PC's monitor and shelf
take theirs first), so a 4:3 screen grows less. Large on a wide screen is about the height of a phone's sideways page and
is laid out as one (`K.side()`, `K.big()`); what's for fingers alone -- small text lifted, the wider reach of a tap -- goes
by `MV.lift`. Check a screen at Large with scratchpad `sc1.sh <tag> <w> <h> <uiScale> <phoneScale> <touch|->`, `sc_rep.sh`.

## The options' tree

`options.lua` is in order: the look and feel, the PC and WoobPad, the 3D map, then `modernUi` over everything WoobOS
puts in place of the game's screens, `modernMenus` the last of those with its own under it. `src/options_tree.lua`
(`SC.tree` in both mains) is how code asks: `SC.tree.on(key, default)` for one of Modern UI's, `SC.tree.menu(key)` for
one of Modern Menus' -- never `option(...)` alone, or Modern UI off leaves it on. `define(mod, rows, leave)` gives the
engine the rows at `game.ready` without those this game hasn't got (each main's list). The engine's own options page looks
only one `visible_if` up, so while Modern UI is off Modern Menus' switches name `modernUi` themselves (`Ot.fit`, the
same tables, changed on `mod.options_changed`). A new takeover: a row here under `modernUi`, its key in
`src/apps/settings.lua`'s `FEATURES` (`has` when only some games have it), a word `settings.opt.<key>`, `docs/options.md`.

## The mod's options in Settings (2026-12-08)

Every row of `options.lua` is in the Settings app too (`src/apps/settings.lua`): Display's `clock24` / `boot`,
Map's `mapObjectives` (a choice) / `mapInvertX` / `mapInvertY`, and a Features section (`FEATURES`: `desktop`,
`woobpad`, `modernUi` and all under it, `deep` how far in; `has` the ones this game has; `featureRows()` makes the list
again on open and when a row changes). A row with `opt = true` is the mod option itself, nothing kept in Settings: read through
`env.option(key, default)` (the mains' `option()`, what the game reads) and set through `env.setOption(key, v)` =
the engine's `ManagerState.new(game):setOption(modId, key, v)` (as OPTIONS / MODS and the update's notice do:
`mod.options` updated, the engine's options.lua written, `mod.options_changed` sent), the game from `Sh.game()`
(the shell's last `render.hud`; nil headless, so the real setter sets nothing there). `valueFor` / `setValue` pick
the store; an option's value can be `false`: never `a and b or c` over it. The theme, text size and Overworld GPS
stay Settings' own values kept in step with their options ("whichever changed last", `Settings.theme` /
`textSize` / `fieldGps`): they were there before the engine's setter was used. Tests: desktop_test swaps
`env.option` / `env.setOption` for a table. In-engine runs that flip one write the engine's options.lua: put each
back with `env.setOption` and the file from a backup (scratchpad `feat_driver.lua`, `FEAT_GEN=gb` on Gen 1 / 2).

## The theme

Light / Dark / OLED: the mod option `theme` and Settings > Display's row, whichever changed last
(`Settings.theme(option)`, as the text size; both mains' `applyTextSize` sets `Kit.setTheme` at load, once a
second and at once from the Settings app). No palette per window: the kit sees to every colour that passes
through it (`src/ui_kit.lua`, "the theme"), each colour table mapped once per theme and kept (weak-keyed, the
same table every frame, so gradient meshes keep):
- **Fills** (`K.col`, gradients): a light neutral or a pale tint goes dark, its hue kept (white, the cards, to
  an elevated grey; near-white grounds to the darkest; OLED black); strong colours, dark ones (shadows,
  dims) and faint whites (alpha 0.35 and under: highlights) stay.
- **Ink** (`K.text` / `K.bold`, `K.ring`, `K.hairline` / `K.vline`, `K.chevron`; `K.ink`): dark ink goes
  light; a strong but deep colour (lightness 0.3 to 0.48: the Mart's `GOLD_INK` prices, a deep green) a lighter
  shade of itself (0.66); light ink and bright strong colours stay. `K.toneFill(c)` / `K.toneInk(c)` give the theme's colour for
  something drawn outside the kit (the desktop's money sign, the menu bar's W).
- **Hand-tuned:** `K.glass` (a faint sheen and edge), `K.backdrop` (a deep wash, OLED black, the lights
  dimmer), `K.glassSwitch` (a dark track, a lighter thumb), `K.hints` (faint light key caps, seen on OLED's
  black bar too), `K.label`'s shadow and `K.glow` as given; `type_art`'s pictures behind the Bag and the
  summary at half; the Size tab's trainer drawn from a white copy (`Sz.trainer().light`).
- **Held** (`K.themeHold(true / false)`, reset each `K.frame`): the Pokémon Center (`V.draw`) keeps its own
  colours. The market stalls (`stall_view`'s `backdrop` / `front`) are held too: the top scene (sky, sea,
  tent, vendor, goods) as the time of day draws it in every theme; in Dark / OLED only the beach below `band`
  (behind the window's panels) goes under one layer of night blue (`DIM_DARK`, 0.62) or black (`DIM_OLED`, 0.86). Preview: scratchpad `stalltheme/`. Images and `G.setColor` calls are
  never touched (the icons, the sprites, the wallpapers).
- **A type's colour is held** (2026-12-07): Steel's `{ 184, 184, 208 }`, Normal's and Ice's are pale tints by the
  fills' rule (lightness 0.55 and up, saturation under 0.5), so a badge drawn through `K.col` went near black in
  Dark / OLED / Retro Dark -- and the party's square tile's white symbol with it (`type_art` halves its alpha
  there too): a blank square. `K.typeBadge` holds the theme round its pill, the party's `typeBadge` round its
  tile and symbol, the Bag's TM type pill / disc and Errands' pill round theirs. A new chip in a type's colour
  goes through `K.typeBadge` or under `K.themeHold`; a type's colour as a backdrop's light or a tint stays toned.
  desktop_test draws badges through a kit of its own with a stand-in atlas and reads each draw's colour.
- **Checks:** desktop_test (the Settings row, the mapping, held), pokedex_test (Dark's garbage); the showcase
  takes `SHOWCASE_THEME=dark | oled` (the kit alone, Settings untouched).

### The glass themes' look (2026-12-03)

Light, Dark and OLED lean on the newer Pokémon games' menus rather than a desktop computer's: a colour per
screen, slanted plates and tabs, a patterned backdrop. Nearly all of it is in the kit (`src/ui_kit.lua`), so a
window gets it without a line of its own; none of it applies in the Retro themes (`retroOn`), which keep theirs.

- **The accent.** `{ 10, 132, 255 }` (`K.UI.accent`, and the copy of it every window's palette has as
  `C.accent`) is drawn as the colour in force: `tf` / `ti` (every colour through `K.col` / `K.ink`, gradients,
  `K.glow`) pass it through `accOf`, kept per accent by the table (weak-keyed: no garbage once seen). A colour
  made from the blue follows: `mix` / `fade` remember what an accent-made colour was made of (`accSrc`) and it
  is made again from the accent. A window never asks: `K.backdrop` sets the accent from its first colour
  (`K.accentFrom(r, g, b)`), the desktop's title strip from the app's colour (`K.accent(K.accentOf(...))`), the
  full-screen host keeps a window's for its next frame's toolbar (`K.accentNow()`, `r.acc`). `K.accentOf(r, g,
  b)` gives a kept colour white words read on (lightness stepped down to a contrast of 3.5 to 1 for the cool
  hues, as the blue it stands in for; the warm ones let brighter, down to 2.3 to 1 at yellow, whose hue turns to
  gold: held to the blue's brightness a yellow was a mustard and an orange a brown, 2026-12-03), nil for a grey (saturation under 0.26: the blue stays). It is one of 24, by the hue alone: an
  accent per shade made garbage for as long as a backdrop's colour eased (each new accent keeps its own copies
  of the blue's colours), where a hue is made once. `accOf` keeps nothing for a colour that isn't the blue's. The accent starts over each `K.frame` / `K.place`.
- **The accent while a window's colour changes** (2026-12-03): asking each eased shade for its accent stepped it
  through every hue between (blue to orange: violet, pink, red; a grey between them: a hold, then a jump). A window
  tells the kit the colour it's easing to, `K.accentTo(c)` (0..255, before `K.backdrop` that frame; every window
  that eases its colour does, the line above its `approach`), and `K.accentFrom` blends from the accent showing to
  that colour's over `ACC_BLEND` (0.3 s, eased, in sixteenths: `mix`, kept). A window that doesn't tell gets a guess
  from how its colour moves (each channel eased at one rate: the rate from the last two steps and their frames'
  lengths, the rest of the way from it); a new guess is taken only asked twice running and well away from the
  last, or once the colour stops -- the guess is the fallback only: a window whose frames step at another pace
  than `K.t` (the GTS on the desktop) threw it off. A grey colour: the blue (`ACC_NONE`, a near-blue blended to,
  then `K.accent(nil)`). A call after 0.3 s without one (another window) takes the accent at once; a second
  backdrop in a frame keeps the first's. `tests/desktop_test.lua` eases three changes frame by frame and checks
  every accent shown lies on the straight way; the scratchpad's `accentwatch_driver.lua` logs them in the game. To leave a colour alone,
  don't write it as 10, 132, 255. `K.accented(c)` for a caller that sets colours itself.
- **Slanted shapes.** `K.slant(b, l, r)`: a bar whose sides lean (LÖVE fills polygons without smoothing: a
  line of the same colour over the edges). `K.titlePlate(title, x, y, w, h, size, align)` (the Bag, the
  Pokémon menu, the summary, OPTIONS, the full-screen host's toolbar; false in Retro or without room: the
  caller writes its title). `K.tabTrack(x, y, w, h, n, shown)` (the slanted track and the accent thumb:
  `K.glassSwitch` and the Bag's pockets; the words on the thumb are white), `K.segmented` likewise.
- **Light.** `K.shine(b)` (a slanted light crossing b every 2.8 s: `K.selection`, a focused filled
  `K.button`), `K.slash(b, a, at, e)` (two slanted bands down a pane: the summary's and the Pokédex's hero,
  the Pokémon menu's chosen card). Both clip with `intersectScissor` and put the scissor back; nothing headless.
- **The backdrop's pattern** (`patternLayer`, after the four lights): two wide slanted bands drifting, and dots
  in the window's colour thinning out from the top right corner: one 32 px picture of two staggered dots,
  repeated through one kept four-corner mesh whose corners (place, texture coordinates, alpha) are set each
  frame with numbers. Nothing where pictures or meshes can't be made (the tests).
- **The desktop** (`src/desktop.lua`): `drawWindowHead` (the slanted tab with the app's glyph and name sliding
  in from `r.winT0`, two stripes, a round close button at the right: the hit is still `winclose`; the menu bar
  keeps the player's name, the tab names the app), `lightStrip` / `lightState` (two strips along the body's
  foot, a run of light crossing each, quick while `r.padN > 0`; the power button's ring green / the pad's
  colour / amber while `deps.notify.unread() > 0`; WoobPad's light by its camera), speaker slots in
  `drawLedge`, the bar's money rolling to a new amount (`r.moneyShown`), an arriving banner under the title
  strip. `src/notify.lua`'s card ends in the app's colour cut on a slant (the colour under the card's own
  rounded end, the card's dark laid back over it from the slant on: no stencil).
- **Rubik** is the face while none was chosen (`Tf.DEFAULT`; `BASE` is Inter, what a face gives way to in a
  language it can't write). Into a Retro theme with Rubik or Inter: the pixel face, the one it replaced kept as
  `typefaceBack` and given back on the way out.
- **Garbage.** Nothing per frame (ten readings of 60 frames after opening the Gear's Bag: 1.07, 0.01, 0.12,
  then 0.00 to 0.01 KB a frame). The first readings carry one-off costs: a hue's accent the first time it's
  seen, and LuaJIT compiling paths taken late. A path taken only now and then is compiled whenever it turns
  hot, so `K.shine` runs the same steps every frame (the light see-through between crossings). The tests'
  garbage readings take the lowest of four where they took the lower of two.
- **Checks:** desktop_test (the accent's mapping, its contrast on five types, Retro keeping the blue, Rubik
  and the way back from Retro); the showcase takes `SHOWCASE_ONLY=Summary,Settings` (scenes by a word of
  their title) with `SHOWCASE_THEME=light | dark | oled`.
- **The accent as words in the dark themes** (2026-12-04): `inkOf` lifts a strong colour's lightness until its
  luminance reaches `INK_LUM` (0.22, about 5:1 on black). An accent is made dark enough for white words on it, so
  drawn as words on the dark it was near black (Settings > Display's indigo, 2.4:1). desktop_test checks five
  accents on Dark, OLED and Retro Dark.
- **Settings' value capsules** are as wide as the row's widest choice at 4.4 (`capsuleW`, at most half the row);
  the label gets what's left. `K.fit` stops at a floor size and the centred value then wrapped onto a second line.
  The draw keeps `t.over` (words wider than their room) for the tests.

### The PC's light strips (2026-12-04)

Settings > Display > Light Strip (`lightMode` default / single / multi) with a row under it, `lightColor` or
`lightTheme`, only the one the mode wants (`displayRows()` rebuilds Display's list on open and when the mode
steps). The palettes are data in `src/light_colors.lua` (`Lc.palette(mode, color, theme)`, nil for Default;
`env.lightColors` in both mains). desktop.lua's `lightStrip` draws a theme as 1.5-unit segments, each blended
between its two neighbouring colours by its absolute x (`LIGHT_STEP` units a colour), so both strips flow as one
band, faster while the pad works. The mixes are the kit's memoised `K.mix`, so nothing is made per frame. The
strips are drawn under `K.themeHold`: the Dark themes would dim a pastel or a white. Glass themes only (Retro's
console has no strips). desktop_test steps the rows, draws every theme and measures the garbage. Driver:
scratchpad `lightshow_driver.lua`.

### The screens' look (2026-12-29)

Every screen in the dialogue and battle boxes' look: solid panels in a bevelled frame over a lip, glossy keys, leaning
outlined lettering, a dark tab board; Retro's on a grid of pixels.

- `src/look.lua` (Lk) draws it, with the dialogue boxes' shader (`src/dialogue_shaders.lua`, `box(scene, pane)`) and
  `src/battle_words.lua`'s lettering (an instance of its own). `K.setLook` hands it to the kit; `K.look()` is it, or nil
  without a shader -- headless, so the tests keep the old drawing. Each shared piece asks it first (`K.glass`, `K.sheet`,
  `K.button`, `K.titlePlate`, `K.tabTrack`, `K.glassSwitch`, `K.selection`, `K.focusRing`, `K.pill`, `K.arrowPill`).
- For a window: `K.key(b, label, c, on, focused, size)` (a button; c nil: slate; `on` false: put out), `K.hero` (a pane
  in a colour), `K.cell`, `K.night` (over a map), `K.plate`, `K.wash`. Each answers false when there's no look: draw your
  own then. `K.keyed()`: a way back or a bar's word is a key here (phones, and wide screens with the look).
- Lettering under 14 device pixels falls back to the bold face. A row of keys shares one size (the Bank's amounts), or
  some fall back and others don't.
- The dark themes: the backdrop and the panels carry some of the screen's colour (`TINGE`); an orange or a yellow barely
  tints the panel (slate mixed with it is a brown). `inkOf` keeps the greys in order: ink, soft, faint.
- `K.col` is for fills: the dark themes turn a white fill dark. A scene's light goes through `Fx.lit` / `Fx.glow`
  (`src/apps/scene_fx.lua`); a sign in the words' colour takes `K.toneInk` first, drawn under `K.themeHold`.
- `K.cap(b, plain, go)`: an on-screen keyboard's key (the nickname keyboard, the Pokédex's search). `Lk.call`: a phone
  call's box in the field, which fades (`src/fieldcall.lua`).
- Paper that is paper (Mail's letter) and a gold that must stay one (Condition's sheen) are drawn under `K.themeHold`.
- The Casino's lobby, Cage and Prize Vault keep their terminal look; only their buttons are the shared keys.

**A Pokémon's name on its big card** (the owner picked this of two looks): `K.nameTitle(s, x, y, size, c, w, a, pale)` writes it in
the display face and returns its width, `K.nameTitleW` measures it. `c` is the card's type colour and must stay the same table
(each view keeps it as `mv.tint`): the eased `mv.r/g/b` would paint a new word every frame. `pale` for a card in the theme's own
paper. Names in rows stay `K.bold`.

**What's chosen** (the owner picked this of three looks): `K.chosen(b, rad, c, here, kind)` draws it everywhere; never a
ring or a tint of a window's own.
- `here`: the cursor is on it. A filled key in c (nil: the screen's colour), darkened by `K.deep` until white reads on it
  (3.4 to 1). It answers white, the ink of everything on the row: the price, the number, the time left too.
- Not `here`: still chosen, while a menu over it or another pane is used. A tint with a bar at both ends (a menu often
  covers the left one); it answers nil, the words keep their ink.
- `kind`: nil a row, `"cell"` on a picture (a white line round it), `"card"`, `"night"` a row on a dark pane in any theme.
- A key that glides from row to row: a row's words turn white when it has come half way (`abs(mv.curY - i) < 0.5`).
- `K.selection` is the same, for a menu's rows; `K.focusRing` stays for buttons, which are keys already. The Casino and
  the slots keep their own.

**Frames, names and money** (the same in every theme):
- `Lk.edge(c)`: the colour of a frame round a message, a menu or the START menu: the theme's metal in HeartGold and
  SoulSilver, else c. `Lk.edge(c, true)` for a key with white words on it, darker in HeartGold.
- A name from the cart goes through `T.titled`, a Pokémon's through `T.called(name, own)` (a nickname is left as typed), a
  description through `T.told` (one line, its shouted names in a name's case). Commands on keys and what people say are
  as they are written.
- Money: the sign is the typeface's own ₽ (`Tf.money()`; the cart's glyph for the faces without one). What the player has
  is in the display face (`D.purse`, `env.purse`), a price in a row in the reading face, both in the colour of the words
  on that surface.

### The DS games' themes (2026-12-31)

HeartGold / SoulSilver and Unova White / Black (`theme` `heartGold` 5, `soulSilver` 6, `black` 7, `white` 8; offered in
`K.THEME_LIST`'s order). Two styles over four palettes, looked at beside the games' own menus and redrawn, nothing taken
from the carts:
- **What to ask:** `K.shape()` = `"johto"` (curves) | `"unova"` (angles) | nil, nil too under `K.styleHold`; `K.style()`
  the same whether held or not, `"retro"` for the Retro themes (what the typeface goes by); `K.pale()` light or dark
  paper. Never compare `K.themeName()` with `"light"`: `K.pale()`.
- **The kit** (`src/ui_kit.lua`): `box` / `gradient` cut corners in Unova (`MV.cut`; what would be a circle is an
  octagon), `K.slant` is a box with a small corner in Johto (`K.corner(h)`, a quarter of the height, 4 at most: keys, tabs and
  titles as glossy capsules looked like a toy's: the owner), `K.slash` a Poké Ball's rings there, `K.echo` the two bars after a plate, the
  title's `MV.stepLine`, `MV.shapeRing` round what's chosen, `K.slate()` a plain key's colour, `MV.BOARD` a tab board's.
- **Behind a screen:** `src/ground_shaders.lua` (`K.setGrounds`), one quad over the whole box: in Johto a Poké Ball in
  the middle and waves along the foot, mirrored (in its corner, on a ground in the screen's full colour, it looked
  lopsided, and an orange's was a tan: the owner), day porcelain with a sixth of the screen's colour and less of a warm
  one, night deep in the colour (a warm one mostly slate: a brown otherwise) with the Pokégear's dots -- a window with a
  big ball of its own leaves it out there (the party); in Unova a grid, its lights and the leaning plates. The dot-and-band backdrop where no shader can be made.
- **A male's blue** is `{ 24, 124, 250 }` in a window's colours, never the system blue: that one is the accent, drawn as
  the screen's colour.
- **Panes, keys, dialogue boxes:** `S.box(scene, pane, form)` (`src/dialogue_shaders.lua`) with `#define JOHTO` /
  `UNOVA`, its `form` uniform from `Lk.send`; the touch panel's `GLASS_JOHTO` / `GLASS_UNOVA`
  (`src/battle_shaders.lua`). Each paper's in `src/look.lua`, the battle UI's and the dialogue's own tables.
- **A message's box in Johto** -- a battle's and the field's words, a question, a menu over a page, a notification, a
  call -- has the keys' shape: `K.corner(h)` and `K.waist(w, h)`, how far its top and foot are drawn in half way along
  (`form.w` in `S.box`). The dialogue view's `box` does it for whatever has a frame; `Lk.box` between `K.say(true)` and
  `K.say(false)` only, or through `K.sayGlass`, `K.sheet`, `K.menuGlass`. A page's own panes keep their round corners.
- **A battle's health boxes** (`plain()` in `src/apps/battleui_view.lua`, `HP` in `src/battleui_shaders.lua`; the owner:
  fights with something at stake, not plain UI): the end facing its Pokémon runs out to a point, `tail` units (< 0 the
  left end; `tailOf`, by the box's height). `ahead()` is that edge -- Johto a sweep, Unova a slant broken off half way --
  and `sd()` the whole outline, compiled into every effect by `Fx.src(name, form)`, so a burn, ice, a Dynamax's storm
  follow it. `trail()` is what's past the point: the first in the Pokémon's type, the second the theme's metal. The type
  goes into the paper toward the point as barbs or bars. A target's line is drawn there too (`aim`). Fainting keeps more
  room round the box (`AROUND`), the stat chips start clear of the point. Without a shader: the plain box.
- **The board under a battle:** `board()` / `curve()` / `grow()` there: the keys take the frame's own curve through the
  touch keys' `V.bow` (top < 0: an arc), and the lit one grows little enough for its ring to stay inside the frame.
- **Letters on pale paper:** `Wd.onPaper(c, k)` (`src/battle_words.lua`): in the pale themes (`HALO`: light, retro, heartGold, white) a dark shade with `halo`,
  the paper's own colour round it, so it reads over a burn or a see-through box too; any other theme's gets c back.
- **Behind the touch keys in Johto** is `Gs.court`, through `K.court(b, clock, r, g, bl, cx, cy, rad, glow)` (false in
  every other theme): a battle court mirrored about cx, near enough without a colour of its own. A window's ground in the
  lead Pokémon's colour was a peach under red, orange and yellow keys, its waves and ball to one side of a page that's the
  same on both (the owner). Its button blinks while a tap is waited for, in place of the turning ball.
- **The touch keys in Johto** have a small corner (`button()` in `src/apps/battlepad_view.lua`: a fifth of the height at
  most), a thin bevel, little gloss, and a curve, the `bow` uniform of `GLASS_JOHTO`: the curve's middle and half width,
  how far the key's top and its foot rise there. `bow(top, foot, x, w)` before a button puts it on the wave across the
  whole panel, the court's own (FIGHT's foot, the row under it, a Yes / No's foot; the words go up with it) ; `V.flat()`
  makes it a plain rounded rectangle (the last row: BACK, the gimmick, SAVE, CLOSE) ; a key with neither is drawn in at
  the waist by a twentieth of its height, one plain arc. The moves aren't on the wave: it leans each of them, and their
  words are level. The shader draws the key's shadow, along the same curve. The focus ring is dark outside: white alone
  is lost on the porcelain. The START menu and SAVE page quiet
  their colours too: `CALM` in `src/apps/startpad_view.lua` mixes each with the theme's tint, takes some colour out and
  evens its lightness, handed to its own instance of the view as `V.tone(c)`, remembered per colour. Turning the hue
  instead made an olive and a violet. A battle's keys keep the types' own colours.
- **The display face:** Nunito's SemiBold with a heavier stroke in Johto (`src/battle_words.lua` `faceFor`), upright.
- **The hardware** (`src/desktop.lua`): `C.shells` by theme, put on by `dress()`, drawn under `K.themeHold` (verbatim),
  `drawTrim` across the chin. WoobPad cuts less off in Unova, or the screen's corner pokes out of the glass.
- **The typeface:** `Tf.themeChanged(style)`: Nunito with Johto, Lexend with Unova, while the player has Rubik or Inter;
  out of a style the face it replaced first, then the next one's.

Tests: the theme loops in desktop_test, gb_test, menus_test, pokedex_test, pokecenter_test and call_test; the shapes in
battleui_test and touchbattle_test. `tests/globals_test.lua` reads every source file's bytecode for a global of its own (a
helper used above its `local` line fails only when that line runs).

### The Retro themes

Retro and Retro Dark (`theme` `retro` / `retroDark`, the kit's themes 3 and 4) are colours and a style, both in
`src/ui_kit.lua` (its "the theme" comment):
- **Colours:** Retro warms the light neutrals (white, the cards, the grounds: judged by chroma, a pale grey's
  HSL saturation runs high) to cream (`CREAM`) and leaves ink alone; Retro Dark is the dark mapping with the
  neutrals pulled to navy (`TONE[4]`'s `h` / `s`). `K.theme()` gives the tone ("light" for Retro, "dark" for
  Retro Dark), so code that asks light-or-dark needs nothing new; `K.themeName()` the theme itself; `darkN`
  is what the hand-tuned dark branches test.
- **The style** (`retroOn` = a retro theme and no style hold; `K.retro()`): `box` square on whole pixels (its
  edges snapped, not its size; a thin one keeps a pixel), `ring` four bars (a thin white ring, a pane's bright
  edge made by hand, becomes the frame's line: white is lost on cream), `K.shadow` a hard L a unit down and
  right and only under what floats (alpha 0.12 up; `K.RP[n].paneShadow` for every pane), gradients flat (a
  white / black see-through sheen or shade not drawn, one colour fading out flat at its mean, two colours
  their mix; no meshes), `K.glow` nothing, texts and `K.rise`'s offset on whole pixels, `K.typeBadge` a
  square tag. `K.glass` is `retroPanel`: by its alpha a bevel (0: a gloss over something coloured), a
  see-through flat wash (under 0.4: what sits on a dark stage under white words), sunk, plain or raised (0.88
  up), then a dark line outside and a light one inside (one line under 1.5 px a unit); a tint keeps its
  colour, solid, its frame from itself, and a bright strong tint goes a shade deeper for the white words on
  it. `K.backdrop` is a flat muted wash and one 16 px repeating stripe picture through one kept quad, a unit
  a texel (a unit is a GBA pixel on the 160-unit page), sliding with the clock; flat where pictures can't be
  made (the tests' stand-in graphics).
- **For screens:** `K.panel(b, kind, tint)` ("sunk" | "raised" | "float") -> true when it drew a retro panel
  (hand-made glass: the party's `pane`, the map's `glass`, the desktop's sheets), `K.stripes(b, clock, c, a)`
  the stripes alone over a ground a screen filled itself (R-Bay, Slots, the trainer card's night, Oak's
  stage, evolution, the catch page), `K.RP` the palette (`panel` / `panelHi` / `panelLo`, `line` / `lineHi` /
  `lineLo`). No new chunk-level constants in slots.lua / desktop.lua / map3d/scene.lua / auction.lua: they
  sit near LuaJIT's 60 upvalues.
- **Held:** `K.styleHold(true / false)` (reset each `K.frame` / `K.place`) is the glass style whatever the
  theme: the Pokémon Center (with `K.themeHold`), the wallpaper (`D.draw`), the stalls' painted scene. `K.themeHold` alone keeps a scene's colours and still squares its
  shapes (the trainer card). Nothing is frosted in retro (`Fr.begin`, `Fr.draw`, `Rd.frost` skipped).
- **The hardware** (`src/desktop.lua` `RF`, one table: the file's functions sit near their local and upvalue
  limits; palette `C.rf[3 | 4]`): `drawMonitor` / `drawPadDevice` hand over to `RF.monitor` / `RF.device` in
  the retro themes, drawn under `K.themeHold` (its colours as given): the room a dark wall with a grid, the
  casing an eight-sided polygon on whole pixels (`RF.chamfer`), two stripes under the bezel either side of the
  W, vents and three status lights along the top, a square power key; the deck (`RF.ledge`); WoobPad a
  chamfered slab. The screen's corner arcs take the retro bezel's colour. The pad is a lift (`RF.pad`: a
  hazard frame, the shaft, the plate at `r.liftK` -- 1 flush, 0 down, reset to 1 each frame and lowered by
  whatever rides it -- a light at each corner): `RF.fx` plays the same queue, timings (`D.PAD`) and sounds as
  the beam, the item drawn through a scissor at the hatch's lip (`RF.ride`: going out it's set down and taken
  down, coming in it's brought up, stands, is picked up); the Poké Ball (`drawPadBall`, `up`) comes up and
  goes down on the plate where it fell and lifted off. desktop_test: both themes draw, an item each way under
  0.3 KB a frame, the queue empties; in-game, scratchpad `padlift_driver.lua`.
- **The typeface:** `Tf.themeChanged(retro)` (src/typefaces.lua), called where the theme is applied: into a
  retro theme with Rubik or Inter it saves Galmuri11 (DotGothic16 where the language lacks it) and keeps the id as
  `typefaceAuto`; out of one, Inter again only if the face is still that one. Nothing on its first call (the
  game loading) or while a face is forced (`Tf.force`, the showcase's `SHOWCASE_FACE`).
- **Checks:** desktop_test (the row's five steps, the mapping, both holds, the typeface's coupling),
  pokedex_test (a window's garbage in both); the showcase with `SHOWCASE_THEME=retro | retroDark` and
  `SHOWCASE_FACE=galmuri`; other drivers through the scratchpad's `themed.lua` (`themed_run.sh <game> <theme>
  <face> <driver>...`), contact sheets by `sheet.py`.

The Pokémon Center's window (`pokecenter_view` `sky`): the device's hour (as the stalls) read when it opens;
day 5-17 (a blue gradient, the sun's glow past the top right and five faint additive rays under a scissor),
evening 17-20 (cool to a pink middle to warm, a glow at the horizon), night (deep blue, eight stars
twinkling); the glints fainter in the evening and at night. Preview: scratchpad `pcsky/` (an `os.date` stand-in).

## Words

Every word WoobOS shows is a key of `lang/en.lua`: `T("app.items")` in code, or a key in a
constant list passed through `T.list(...)` (the hints, the menus), which keeps one translated copy
per language so a draw makes no tables. Built-in apps name themselves with `labelKey`; another
mod's app keeps its plain `label`. `T.f(key, ...)` formats (toasts: an action, not a draw). The
models (`inventory.lua`, `mailbox.lua`, `mart.lua`, `auction.lua`) return reason codes; the windows
show `reason.item.<code>` / `reason.mail.<code>` / `reason.auction.<code>` (the Mart's clerk says its own, `mart.say.*`).
A new word: add it to `lang/en.lua` and the other seven. desktop_test reads every `.lua` under `src/` and `main.lua`:
every key the code names (by any first segment English has) is in English, every English key is used -- named whole,
made from its own prefix (`"casino.game." .. id`), or one of the families made with a part in the middle (`BUILT`:
the News's stories) -- and every language has every key with the same format specifiers in the same order (`%s`,
`%d` ...). A name in the game's capitals goes through `T.titled` ("POKéMON LEAGUE" -> "Pokémon League"; HP / PP /
TM / HM and words with digits kept; a cased name left alone), a number's thousands through `T.commas`: never a copy
of either.

Every font the kit makes gets the engine's Plain Pixel face (`assets/fonts/plainpixel`, CC-BY 4.0,
bundled with the engine for translations) as its fallback, at the font's own size: Latin keeps
LÖVE's default face, and kana, CJK and anything else it lacks come from Plain Pixel. (Not through
the engine's `UiFont.attach`, which snaps to 15 px steps: kana came out half-size at some sizes.)
A language needing glyphs Plain Pixel lacks would need a font of its own.

Language files are data: `src/i18n.lua` loads them with an empty environment. The engine has no
language setting and `mod.options` can't be set from code, so the Settings app's choices live in
`mod.cache` (`src/settings.lua`).

## Wallpapers

`classic` is the desktop's own gradient. The others are painted once into a canvas the size
they're shown at (a stencil rounds the corners) and drawn with one `draw` a frame; a new canvas
only when the choice, the size or the game changes (at most 32 kept, three per wallpaper: the oldest let go). While
the window is being resized (its size changed in the last 0.15 s, followed on every draw) a wallpaper that already
has a canvas draws its biggest one stretched instead of painting a new one a frame. Each drawn wallpaper is a
painter in `src/wallpaper.lua` (`PAINT.<id>`, window pixels, the game's two colours) plus a
`wall.<id>` word. Pictures in `wallpapers/` are loaded with `mod.assets:image` and placed by
`Wall.place(iw, ih, w, h, fit)`: `fill` (one scale, cropped from the centre) or `stretch` (each side
to the screen's), the `wallpaperFit` setting; the fit is part of a picture's canvas key.

## Shared pieces, and the rules they keep (the audit's Medium round, 2026-12-11)

One of each; a window that needs one asks for it rather than keeping a copy:

- **Words** (`src/i18n.lua`): `T.titled(s)` for a name in the game's capitals, `T.commas(n)` for thousands (negatives
  too). Models get them as `deps.titled` / `deps.commas` from both mains; the Game Boy data's `Gd.title` goes through
  `Gd.setTitler(T.titled)`.
- **Money** (both mains): `env.drawMoney(n, x, y, size, c, align, measureOnly)` -- `align` true / "right": x is the
  right edge, "center": its middle; `env.money(s)` the wallet (set on every game). A window's `money` is
  `local money = env.drawMoney`.
- **The kit:** `K.TYPE` (the type colours; windows take `TYPE = K.TYPE` in their constructor), `K.switch(x, y, k)`
  (the one on / off switch, 14 x 8, `k` 0..1 eased by the caller), `K.stepQty(n, d, top, wrap)` (a quantity
  stepper's rule: clamps, or wraps with `wrap`), `K.soundQueue(n, now, play)` -> `later, tick` (a sound after a
  delay; a full queue plays its soonest at once rather than dropping one), `K.glowBegin()` / `K.glowEnd()` around a
  run of `K.glow`s (one blend switch; `K.glow` draws a kept radial image LÖVE batches).
- **Toasts:** a window's `toast(text, bad)` reads a missing `bad` as good; a bad one passes `true`.

Rules that came with them:

- **A window going while a finger is down** gets `"cancelled"` for every finger it owns and the release taps
  nothing (`dropTouch` in src/desktop.lua; the casino's host does the same for a game it leaves).
- **A host set aside under another screen** is parked whole and put back, never closed and reopened:
  `Tm.park()` / `Tm.unpark(was)` (the touches cleared, a release waited for), `Gp.park` / `Gp.unpark` (the Kanto
  Gear's app under a battle's menu).
- **Big canvases are let go when their screen closes:** `R.release()` (the 3D map's buffers, from the scene's
  close), `K.glassRelease()` (the page turn's frost, from the OPTIONS and modern menus' close).
- **A draw into a canvas restores the canvas it found** (`G.getCanvas()` before the push, `G.setCanvas(outer)`
  before the pop) and only the drawing itself is in a pcall; the caller follows with `K.rescissor()`.
- **No closures or per-call tables in a draw** (the 3D map's `R.dusk`, the trainer card's helpers moved to factory
  level). Text widths are memoised per font and string (the kit's `fontWidth`, 4000 at most); the hints' button
  device is read once per `K.hints` call.
- **Options gate what they name:** Settings shows "Kanto Gear Battle Menus" only while `env.gearBound()`; WoobPad takes
  the PokéNav's START row only while `pokenavOn()`; R-Bay settles a bid whose listing can't be rebuilt as a lost
  auction refunded whole (`dropStale`); a GTS trade's evolution is applied on close (`Gx.evolveNow`) when its scene
  never played.

## Garbage

(A draw that can error is pcall'd by its host, which also pops the graphics stack back to where it was before it --
`K.depth()` / `K.unwind(d)` in the kit, `Gs` in src/shell.lua -- so a window failing between its own push and pop
leaves no canvas, shader or scissor in force and the stack doesn't grow a level a frame. `Lt.begin` starts over after
a frame that never reached `Lt.finish`.)

The desktop draws every frame. Its draw makes about 0.17 KB a frame in the engine; keep it there:
no table literals or closures in a draw, rectangles from `K.R`, colours from constants or the
memoised `mix` / `light` / `dark` / `fade` (their identity keys the gradient meshes), engine modules
kept (never the mod's `require` per frame), the clock read once a second. The windows too: their
rows are made after a change, never in a draw; item icons and their quads are kept in `main.lua`
(the engine's own icon calls build strings every call). The Items window draws about 0.12 KB a
frame on FireRed and 0.33 KB on Emerald.

## Tests

From the gen1recomp root (the mod is linked as `mods/woob_os`):

```bash
luajit mods/woob_os/tests/desktop_test.lua [firered|leafgreen|ruby|sapphire|emerald]
luajit mods/woob_os/tests/pad_test.lua [firered|leafgreen|ruby|sapphire|emerald]
luajit mods/woob_os/tests/map3d_test.lua [firered|leafgreen|ruby|sapphire|emerald]
luajit mods/woob_os/tests/gps_test.lua [emerald|firered|...]
luajit mods/woob_os/tests/pokenav_test.lua [firered|leafgreen|ruby|sapphire|emerald]
luajit mods/woob_os/tests/gb_test.lua [red|blue|yellow|gold|silver|crystal]
luajit mods/woob_os/tests/pokecenter_test.lua [firered|leafgreen|ruby|sapphire|emerald]
luajit mods/woob_os/tests/world_test.lua [firered|leafgreen|ruby|sapphire|emerald]
luajit mods/woob_os/tests/world3d_test.lua [firered|leafgreen|ruby|sapphire|emerald]
luajit mods/woob_os/tests/menus_test.lua [firered|leafgreen|ruby|sapphire|emerald]
luajit mods/woob_os/tests/scenes_test.lua [emerald|firered]
luajit mods/woob_os/tests/touchbattle_test.lua [emerald|firered|leafgreen|ruby|sapphire]
luajit mods/woob_os/tests/pokedex_test.lua [emerald|firered]
luajit mods/woob_os/tests/optscreen_test.lua
luajit mods/woob_os/tests/casino_test.lua [firered|...] [roulette|blackjack|holdem|race|fight]
luajit mods/woob_os/tests/run_all.lua            # every file on every cart it covers, a line each
SHOT_DIR=<dir> POKEPORT_GAME=firered POKEPORT_VERSION=firered \
  POKEPORT_DRIVER=mods/woob_os/tests/drivers/desktop_probe.lua love .
# the transitions in the running game (Gen 3), checked: add LOVE_GRAPHICS_USE_OPENGLES=1 for Android's GL
SHOT_DIR=<dir> POKEPORT_GAME=emerald POKEPORT_VERSION=emerald POKEPORT_DRIVER_PACED=1 TRANSITIONS_AUTO=1 \
  POKEPORT_DRIVER=mods/woob_os/tests/drivers/transitions.lua love .
python tools/modkit.py lint mods/woob_os
```

What the headless tests can't see (real canvases and shaders) the transitions driver checks in the game
(`TRANSITIONS_AUTO=1`, `SHOT_DIR/driver.log`, 31 checks, about three minutes): each of its eight screens whole
within its way in (+0.25 s), gone within its way out of starting to leave, nothing (canvas, scissor, shader)
left set as each of our hosts' draws returns -- the driver wraps `Tm.draw`, `Ts.draw`, `D.draw` and WoobPad's,
since the shell's push / pop hides a leak by the frame's end -- nor at a frame's end; the dream's shader
(`Tm.dreamMade`), the drawer's frosted glass (`D.frostMade` -> `Fr.made`) and the Pokémon Center's lighting
(`Lt.made`, the nurse's own script in Oldale / Viridian) made. It logs the renderer, so an ES run shows
"OpenGL ES". Back up the saves, options.lua and settings.lua around it (a new game, never saved).

The headless test draws through a stand-in for `love.graphics` and checks the rows, the boot, the
warm return, logging off, the bedroom, the options, every window shape and the garbage. The probe
walks to a real Pokémon Center PC, runs Boxes and Items through the game's own scripts and takes
shots (`d*.png`); then START, the watch's row, every app on the watch, a banner over the field and
a tap on it (`w*.png`); then the Town Map and the Fly map in 3D (`t*.png`); on Ruby / Sapphire /
Emerald the PokéNav's Phone and Condition (`n*.png`). `pad_test.lua` covers the START row, WoobPad's screens and apps,
`ctx.over`, every notification's source, the banners and their setting, and the garbage.
`map3d_test.lua` covers every region's model, the towns' facts and badges, the player's cell, the
D-pad reaching every town, the takeover's hand-backs (Fly, B, START, the setting, the other
family's module), Fly's refusals, the words and the garbage.
