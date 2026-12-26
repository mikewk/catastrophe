# Cat-astrophe

A 2D metroidvania in Godot 4.7 starring a cat. Abilities gate progress across
zones (Alley, Basement, Sewer, House, Barn, Rooftop, Park, Dark Forest); combat is a
scratch attack plus energy-powered specials.

## Running

Open the folder in Godot 4.7 and press **F5**. The game opens on the title
screen (`scenes/main/title.tscn`): the logo over shots of the alley, basement
and sewer taking turns, and its options, chosen with up / down (stick, D-pad,
arrows, W / S; the stick steps once per push, again when it's back to
neutral or every 0.25 s held over, `stick_repeat`) and picked with A / Enter /
Space, or with the mouse; the
selected one glows yellow; Difficulty sets how hard a new game is
(see Spawn points, dying and difficulty). **Continue**, there once a game's been saved, goes on
with one (see Cat beds and saved games). **New Game** starts the story: so far, the
[introduction](docs/design/introduction.md), in the house, and the first rooms of
[Act 1](docs/design/act-1.md), in the alley. **Arena** starts a [local two-player duel](docs/design/arena.md). The first
controller to press OK joins as Sam, the next as Rosie. One player can
use the keyboard. Both start with nine hearts and Dash.
**Testing → Test World** is the
old New Game, rooms linked by portals with quests of their own, starting in its
hub with no abilities. In both, the debug controls work as ever, but F4 / LB /
RB don't switch test rooms, since a world isn't one of them.
**Testing → Test Rooms** starts in the AI arena with every ability, the test rooms a
press of F4 / RB away. The test room with every mechanic has its
controls in its on-screen hint; through the door on the right is a gallery
with one pen for each of the 53 BESTIARY creatures (two floors; stairs at the
far end).

| Action | Controller (Xbox) | Keyboard |
|---|---|---|
| Move | Left stick / D-pad | WASD / arrows |
| Jump | A | Space / Z |
| Scratch (+up, +down in air) | X | J / X |
| Special (25 energy) | Y | K / C |
| Sprint (needs Dash) | B / RT (hold) | Shift / L |
| Look around | Right stick | Numpad 8 / 4 / 2 / 6 |
| Rest (at a cat bed), talk, use | Up | Up |
| Bed menu (asleep in one) | Y | K / C |
| Pause (shows the map) | Start | Esc |

On a stick (a controller's or the touch joystick), the cat's speed follows
how far it's pushed: nothing within the dead zone (20%), rising evenly to
full speed at half way and beyond (`Player.move_scale`); keys and the D-pad
are always full speed. The walk cycle gives way to the run above 60% of the
run speed (90 px/s, the stick about 38% pushed) and comes back below 80
px/s, each played faster or slower to suit the speed (`CatVisual`).

The [scratch](docs/design/scratch.md) reaches 68 pixels sideways and 45 pixels up or down from the cat’s centre.

**Options** on the title or pause screen opens [Appearance](docs/design/appearance.md). Up/down selects coat or eye color. Left/right changes it. Tap Sam, Rosie or a swatch to select directly. Each coat remembers its own eye color. LB/RB or Q/E switch sections. B or Esc goes back.

See the [player customization development plan](docs/design/player-customization.md) and [design handoffs](docs/design/customization-handoffs.md) for planned equipment, transmog and animations.

[Control hints](docs/design/control-hints.md) follow the last keyboard, gamepad or touchscreen input, including while paused. Options → Controls opens on the last device used and stays on the selected page while you edit.

### Rebinding controls

From the title or pause screen, choose Options → Controls. Move left or
right on the device row to change pages. On the next row choose Character
or Menu. Navigate up or down to scroll, or use the wheel or page arrows.
From the device row, Up jumps to Save Bindings.

Select a slot and press a key, gamepad button or trigger within six seconds.
Repeat a secondary binding to clear it. Every primary is required. Conflicts
within a device and category clear the old slot and show a red warning.
Change OK / Select or Esc / Back first to free their inputs. F1–F12 and
View remain debug shortcuts. Use Swap sticks to exchange movement and look
or menu navigation and map pan. On a touchscreen, tap two buttons to swap
their positions. This page is disabled without touch support.

Save Bindings applies all devices together. Cancel abandons the draft.
Defaults resets just the selected device in the draft. Back or changing
tabs asks before discarding unsaved work. Your previous bindings stay
active until you save. Settings persist locally in user://bindings.cfg.

### Touch controls

Under Options → Controls → Touchscreen choose Small (original size),
Medium (25% larger) or Large (50% larger), then Save Bindings. This
scales the four action buttons and their spacing. Defaults restores Small.

Touch and drag in the upper-right quarter during gameplay to look around.
The camera stick appears only under active input. Lift to snap back to the cat immediately. You
can move with your left thumb at the same time. Pause still takes priority
and the map keeps its drag and pinch gestures.

On phones and tablets, keyboard or gamepad input hides the overlay and
releases held virtual controls. The next touch restores it and works immediately,
including the pause button on the map. Connecting a controller alone leaves
the overlay in place.

The game shows touch controls (`scripts/ui/touch_controls.gd`,
on a layer over the HUD): touch anywhere on the left half of the screen and a
joystick appears under the thumb (analog; letting go hides it, leaving a faint
one as a hint); four buttons at the bottom right sit like a controller's: jump
(bottom), scratch (left), special (top) and dash (right, held to sprint); the
pause button at the top right opens the map, and tapping it again goes back.
While paused (the map, a banner) only the pause button shows and the buttons
let go; a thumb kept on the joystick carries on afterwards, and crossing into
another room doesn't let go of anything, so the cat keeps going; the
menus (title, map) take taps as clicks. There are no debug controls on touch
yet.

They come on by themselves when `TouchControls.is_mobile()`: the web build in
a browser on Android or iOS (Godot's `web_android` / `web_ios` feature tags),
on an iPad (whose Safari says it's a Mac, so: `web_macos` with a touchscreen),
or a native Android / iOS build. `GameState.touch_controls` holds the choice;
elsewhere it's off and there's no way yet to turn it on.

Specials: **Spin** (press Special), **Pounce** (down + Special in the air),
**Dash attack** (Special while sprinting). With **Pounce Slam**, every Pounce
smashes cracked floors and lands with a shockwave. With **Thick Coat**,
brambles, nettles and cacti don't hurt. See [abilities](docs/design/abilities.md).

Stamina (yellow bar, shown once Double Jump or Wall Climb is found): a double
jump costs 5, climbing up a wall costs 4 a second, and it comes back at 10 a
second only while standing on the ground. The cat starts with 20. With Dash,
hold Sprint while climbing to go up faster; it costs the same stamina for the
height gained.

Test tools: **F1** unlock all abilities (the game starting in the AI arena
starts with them all), **F2** remove abilities, **F3**
refill hearts, energy and stamina, **F4** / **Shift+F4** next / previous test
room. They work in debug builds, and in release exports (such as a web build)
while the project setting `catastrophe/debug/test_tools` is on; turn it off
before shipping.

The controller plays normally until **View** (or **F8**) turns on its debug
controls, and View again turns them off. While they're on, the test rooms show
their control help at the top of the screen (and the AI arena its line at the
bottom and its enemies' names over their heads), and:

| Button | Debug control |
|---|---|
| **LB** / **RB** | previous / next test room |
| **Left Trigger** | spawn another set of enemies (AI arena) |
| **Right Trigger** | defeat every enemy in the room and refill the cat |
| **D-pad left / right** | previous / next enemy type (AI arena) |
| **D-pad up / down** | rank the enemies up / down: normal, elite, ultra (AI arena) |
| **R3** (right stick click) | every ability on, or (with them all) off; F1 / F2 on the keyboard |
| **L3** (left stick click) / **F12** | spawn on the floor or on the platforms, each subtype on a platform of its own (AI arena) |
| **B** / **F9** | freeze enemies: every enemy stops where it is (AI, movement, animation, touch); they can still be hit |
| **X** / **F10** | god mode: the cat takes no damage |
| **Y** / **F11** | show hitboxes and collision shapes |

The freeze, god mode and hitbox toggles stay on after the debug controls are
turned off (to test with them), and the HUD lists whichever are on under the
hearts. While debug is on, its gamepad shortcuts temporarily override character
bindings. Menu bindings stay available. The keyboard's F-keys work either way.

## Layout

```
assets/          art and audio packs (see assets/README.md)
BESTIARY/        enemy sprite pack; must stay at the project root (see its README)
scenes/          player, enemies, world objects, rooms, UI, main game scene
shaders/         attack effects (claw slash, energy specials, impacts) and enemy hit flash
scripts/
  autoload/      GameState: abilities, hearts, energy, stamina, the cat's coat
                 and eyes; Bindings: the player's controls; ControlHints:
                 prompts for the device in use; Saves: saved games;
                 Quests: how far each quest's got
  combat/        Hitbox / Hurtbox
  player/        cat controller and sprite animation
  enemies/       Enemy base class and BestiaryEnemy (any BESTIARY creature)
  effects/       ShaderBurst: attack effects drawn by a shader on a blank quad
  world/         rooms, soft blocks, spikes, pickups and zone mechanics
                 (pulley crates, cobwebs, water, rafts, gates, valves, vents,
                 ladders, hay bales, hoists, crumbling tiles, wind,
                 bouncers, fountain jets, thorn walls, pressure roots, bees)
tools/           project setup, room baking and art generation (tools/art/)
tests/           scripted playtest
docs/design/     design notes and plans
```

## Tools

Rooms can be sketched as text maps in `tools/rooms/<name>.txt` (legend at the
top of `tools/bake_room.gd`) and baked into scenes:

```
godot --headless res://tools/bake_room.tscn -- test_room
```

`python3 tools/reach.py <room>` (Python 3 with numpy) works out where the cat can
get to in a room from each way in, from its text map, with the abilities given:
`--with wall_jump`, `--map` to draw it, `--skill perfect` to be sure something
can't be reached. The smoke tests' `act1` section plays the ways it finds through
the story's rooms, button by button (and skips that without numpy).
`python3 tools/gates.py` does it for all of the story's rooms at once, across their
links: that each ability opens what it should and nothing sooner
(`tools/world/gates.json`), and that there's always a way back.

A room can also have `tools/rooms/<name>.decor.txt`, which picks its tileset,
wallpaper, floor and platform finishes and furniture (format at the top of
`tools/bake_room.gd`). Zone tiles are drawn at 2x so the furniture is in
proportion with the cat; the art is visual only and collision always comes
from the text map.

Zone art is generated. Each zone has a Python
script (Python 3 with Pillow) that draws its ground tiles, one-way platforms,
back walls, soft blocks, hazards, mechanics, props and parallax backgrounds
from a palette and style settings at the top of the file:

| Script | Zone look |
|---|---|
| `tools/art/house_art.py` | Victorian terrace on a sunny morning: a brick-and-plaster cut-away with floorboard, carpet and quarry-tile floors, bookshelves, wall shelves and worktops, damask / floral / oak panelling / kitchen tile walls with windows onto the back gardens, cardboard boxes, toy bricks and potted cacti, living room (fireplace, chesterfield, piano), hall and study (grandfather clock, coat stand, desk, globe, glazed bookcase, library ladder) and kitchen (range, dresser, butler sink, table) props, a cat basket, the backs of the next terrace and gardens with washing lines |
| `tools/art/house_rooms_art.py` | The further rooms' furniture, in the house's palette: conservatory (palm, ferns, orange tree, birdcage, wicker chair), study (goldfish, typewriter, stuffed trout), music room (harp, gramophone, cello), nursery (rocking horse, dolls' house, toy chest, cot, blocks, teddy, kite) and long gallery (armour, busts, portraits, chandeliers) |
| `tools/art/alley_art.py` | Overcast alley: brick and concrete kerbs, fire-escape grates, cardboard boxes, rusty nails in pit traps and broken glass elsewhere, sky and city skyline |
| `tools/art/basement_art.py` | Dim, dusty basement under bare bulbs: concrete, wooden shelves, cinder block / brick / wood panelling, cardboard boxes, broken jars on floors and glass on walls and ceilings, the pulley crate and cobwebs, dark storage depths |
| `tools/art/barn_art.py` | Working farm at golden hour: timber floors with straw, rafters, red and honey plank walls with open doors onto sunlit fields, cardboard boxes, barbed wire, hay bales and hoists, stalls and animals, tools and feed, hayloft clutter, sunbeams and lanterns |
| `tools/art/rooftop_art.py` | Old terraced roofs at sunset: slate roofs (flat and 45-degree slopes) with lit ridges, gutters, brick / slate / render walls, cardboard boxes, hot chimney vents and sparking wires, crumbling tiles, wind leaves and streaks, chimneys, aerials, dishes, pigeons, nests, dormers and skylights, a sunset city skyline |
| `tools/art/park_art.py` | Formal gardens on a spring morning: lawn-topped earth, tree branches, hedge / garden wall / trellis backdrops, leaf piles, stinging nettles and brambles, a pond with lily pads, bouncy mushrooms, trampolines and fountain jets, benches, lamps, bins, signs, flower beds, planters, topiary, a cat statue and a fountain, avenue trees and a glasshouse |
| `tools/art/dark_forest_art.py` | Ancient, overgrown forest at night, moonlit and misty: mossy earth, crumbling ruin ledges, trunk / root / ruin backdrops, rotten logs, sticky sap and brambles, thorn walls, pressure roots and bee nests, trees with faces, stumps, toadstool rings, glowing eyes, owls, ravens, will-o'-wisps, hanging vines and mist, a moon over misty pines |
| `tools/art/sewer_art.py` | Concrete storm drain lit by glowing slime and fungi: slimy concrete, pipes to stand on, drain concrete / mossy concrete / culvert walls, soggy cardboard boxes, toxic slime puddles and drips, water, sluice gates, valves, steam vents and rafts, tunnel mouths in the dark |

After changing one (here the basement):

```
python3 tools/art/basement_art.py
godot --headless --import            # picks up new images and scripts
godot --headless --script res://tools/build_zone_tileset.gd -- basement
godot --headless res://tools/bake_room.tscn -- test_basement
```

`build_zone_tileset.gd` packs a zone's tiles into one atlas (tiles keep their
places in it, and new ones go at the end, since rooms are baked with them)
(`assets/tilesets/<zone>/TileAtlas.png`, embedded in the tileset), so a
room's tiles draw in a few batches instead of a draw call per change of
tile; rooms still ask for tiles by name.

To review art, `tools/art/contact_sheet.py <zone> out.png` lays every image
out on one sheet, and `tools/room_snapshot.tscn` saves a picture of a whole
baked room (it needs a display; on a server use a virtual one):

```
xvfb-run godot --rendering-driver opengl3 res://tools/room_snapshot.tscn -- test_sewer out.png
```

`tools/art/preview_room.py <room> out.png` draws a rough version without
Godot. Shared drawing helpers are in `tools/art/pixelkit.py`.

The title screen's art is generated too. `tools/art/title_art.py` draws the
logo (`assets/ui/title/logo.png`, with its glow and the light of its cracks
on layers of their own, which the title screen pulses and flickers), and
`tools/title_shots.tscn` retakes the background shots of the early zones'
test rooms (`assets/ui/title/bg_<zone>.png`; it needs a display too):

```
python3 tools/art/title_art.py
xvfb-run godot --rendering-driver opengl3 res://tools/title_shots.tscn
```

The menu text is Press Start 2P (`assets/fonts/`, SIL Open Font License),
imported without antialiasing, hinting or subpixel positioning so it stays
crisp; drawn at 16 px, each of its pixels is 2x2.

In room maps a hazard (`^`) turns to face away from the ground it touches, so
it can line floors, ceilings and walls. A row of floor hazards with solid
ground at both ends, level with it, counts as a pit trap; in the Alley only
pit traps get rusty nails. A hazard costs a heart and sends the cat back to safe ground; touching
one again while it still can't be hurt sends it back all the same (no
heart), and a spot touching a hazard is never taken as safe ground, so
hazards can't be crossed by taking a hit and walking on. Every hazard,
whatever its art, has the same telegraph (`Spikes`): a red haze rising from its base, gently pulsing, and
a white glint that runs along rows of hazards every 2.5 s
(`shaders/hazard_glint.gdshader`).

`!` in a map is a hazard that Thick Coat never softens: the same as `^`, but
where the zone's `^` is a prickly plant it's something else (the park's broken
railings, the house's mirror shards, the dark forest's void crystals). `K` is
cracked floor, for Pounce Slam (`CrackedFloor`).

### Spawn points, dying and difficulty

Dying brings the cat back by the portal it came into the room through:
each portal has a spawn point (`Portal<id>`, e.g. `PortalW8`, under the
room's Spawns) that the baker works out, the safe spot nearest the opening
by the way in: on ground or a platform at least 3 tiles wide, 2 tiles inside
the room's edge, nothing hazardous (hazards, water, cobwebs, bouncers,
crumbling or floating ground, steam, jets) within 3 tiles. A `spawn <portal>
x y` decor line places one by hand. `Default` (`P` in the map) is where a
room's entered without a portal (the game's start).

Enemies may be placed near spawn points, but the cat must have time to
react: `SpawnRules` (`scripts/enemies/spawn_rules.gd`) has each type's
threat (how fast it closes in, its reach and wind-up, its shots' range and
speed), and an enemy must need at least 1 s to land a hit on a cat at the
spawn point, and be at least 6 tiles off (a grey rat, dashing at 150 px/s,
about 10 tiles; a slime about 6). The baker warns about any that's too near,
and the smoke tests check the test world. New enemy types need a line in
`SpawnRules.THREATS`.

**No enemy may be placed within its attack distance of a cat bed.** That's how
far off the type goes for the cat from (`attack` in its `THREATS` line, by rank
where it differs): where it lunges, dives, shoots or casts from, or starts its
rush. It's a straight line, walls or no, and comes on top of the rules above.
The baker won't bake a room that breaks it.

The difficulty (`GameState.difficulty`: Easy, Normal or Hard, Easy by
default) is set on the title screen (Difficulty: pick it, or left / right
on it, to step it), and a saved game keeps its own. For now it decides only
what dying does: on Easy the room stays as it was (beaten enemies stay
beaten); on Normal it starts afresh, as if just entered; on Hard the cat goes
back to the last cat bed it rested in (or where the game started), and every
room's enemies come back.

### Healing beams

A **healing beam** (`HealingBeam`; `sun x y` in a room's decor file) gives the
cat back half a heart every 0.75 s while it stands still in it: a shaft of sun
outdoors, a curtain of light indoors, in its zone's colour. It can be used
any number of times, and doesn't save, refill energy or bring enemies back. No
enemy may be placed within its attack distance of one. See
[healing beams](docs/design/healing-beams.md).

### Cat beds and saved games

A **cat bed** (`CatBed`; `bed x y` in a room's decor file, one a room at most)
is a save point: press up at one and the cat curls up in it, which refills it,
brings every room's enemies back and saves the game. Until then, enemies the
cat's beaten stay beaten when their room's entered again (in the test rooms,
which have no beds, they come back). Any press gets it up but Special, which
opens the bed's menu: **fast travel** to any other bed found, chosen on a map,
and equipment (to come). The test world has six: in the hub, the pantry (next
door to the Double Jump shrine), the attic, the music room, the cellar and the
walled garden. The map marks each one the cat has walked up to, and on Hard
picks out in gold the one dying goes back to. The test world always has fast
travel; elsewhere the story switches it on and off
(`GameState.set_fast_travel`, `set_bed_closed`).

Games are saved in three slots (`Saves`, `user://saves/`; in a browser, that
browser's own storage). A game also saves by itself as it goes on (an ability
found, a new room), but always starts again in the last bed. New Game asks
which slot once there are saved games, and before replacing one. The test
rooms aren't saved. See [save points](docs/design/save-points.md).

### The story and the test world

They're quite apart (`WorldData.use`): rooms, quests, characters and where a new
game starts. A saved game says which it's in ("Test World" in the menu); ones
from before there were two are the test world's.

| | The story | The test world |
|---|---|---|
| Rooms on the map | `tools/world/world.json` | `tools/world/test_world.json` |
| Built for the game | `data/world.json` | `data/test/world.json` |
| Quests and characters | `data/quests.json`, `data/npcs/` | `data/test/quests.json`, `data/test/npcs/` |
| The tools | as they are | with `--world test` |

`tools/world.py`, `tools/quests.py` and `tools/world_editor.py` all take `--world
test` (or `CAT_WORLD=test`). Room maps are all in `tools/rooms/`.

### Audio

Options → Audio on the title or pause screen adjusts Master, Music, Ambience,
Voices and Effects. Use LB/RB or Q/E to change tabs, up/down to pick a channel,
left/right for 5% steps and OK to mute or restore. Tap a bar to set its level
or the channel name to mute. Settings persist across save slots on this device.
See [House audio](docs/design/audio.md) for the playtest route and clip layout.

### NPCs and quests

Press up at someone to talk. Marks over their heads: `!` a quest to give, `?`
one to finish, a speech bubble for a part in one. The **Journal** on the pause
screen has the quests and what the cat's carrying, and the map marks where to
go next in rooms it shows. The story has three so far: Bored, the cat's own, then Biscuit's Crumbs and Bad Cat; Low Voices, out in the alley, leads into Act 1. The test world has five: from Barnaby (the hub), then
Pip (the pantry), Mrs. Tulk (the kitchen) and Barnaby again (The Rounds, which
tries out exploring, a spot to reach, either-or objectives and a choice of
reward), and one that starts with half a sheet of music in the music room. The linen room, off the hall, is
locked until Mrs. Tulk's is done. In the world's rooms F6 picks a quest, F5
steps it on and F7 resets it (D-pad right / left, up and down with the debug
controls on).

Edit all of it with `python3 tools/world_editor.py --tab quests`: quests and their
requirements, characters and conversations, items, where things are put, a map of
which quest unlocks which, and a simulator to try the story out. Unfinished quests
are saved as drafts, which the game leaves out. They're data files: see
[NPCs and quests](docs/design/npcs-and-quests.md), and after editing them by hand
run `python3 tools/quests.py check`.

Rooms use a zone with `tileset <zone>` and `background <zone>` in their decor
file; `tools/rooms/test_<zone>.decor.txt` shows every wallpaper and prop. **F4**
(or **RB**, with the debug controls on) goes to the next test room and
**Shift+F4** (or **LB**) to the previous one (see Test tools above).

Basement mechanics:

- **Pulley crate** (`C` in maps): a block of `C` cells is a crate resting in a
  low passage; it's hauled up into the shaft of open cells above it (3 cells
  or more) and dropped again. The gap stays open just long enough for a
  sprinting cat (Dash), worked out from the crate's width and the cat's run
  and sprint speeds. It's harmless: a cat that's too slow is shoved back out
  the side it came in from.
- **Cobweb** (`W`): slows running and falling to 40% while touching it
  (`web_slow` on the player). Any scratch or special tears it down; it's back
  when the room is entered again.

Sewer mechanics:

- **Deep water** (`~`): a hazard like spikes: a heart, and back to the last
  safe ground. Each connected block is one pool; put solid ground under it.
- **Raft** (`F`, on the water): a solid platform (it can't be dropped
  through) that floats on the pool, rises and falls with it, bobs, and dips
  under the cat. It isn't remembered as safe ground, and it settles on the
  floor if the pool is drained.
- **Sluice gate** (`G`) and **gate valve** (`V`, red): scratching the valve
  winds the nearest gate up into the ceiling above it.
- **Drain valve** (`D`, blue): scratching it drains the nearest pool, and
  scratching it again fills the pool back up. A cat caught in a filling
  pool goes back to the bank: a pool's floor is never remembered as safe
  ground. Valves are remembered (`GameState.set_world_flag`), so gates stay
  open and pools stay drained (or full) when the room is entered again.
- **Prop tops**: the cat can stand on some furniture and window sills
  (`PropTop`, placed by the baker from `PROP_TOPS` in `tools/bake_room.gd`:
  bookcases, pianos, dressers, fireplace mantels, desks, tables, grandfather
  clocks, ranges, sinks, sofas, armchairs and sash window sills). They're
  one-way, like platforms (down and jump drops through), and only the cat
  collides with them (the `prop_tops` physics layer): enemies, bales and
  shots pass through, and spawn points and the map ignore them. They count
  as ground, so keep such props away from walls and ledges that gate an
  ability.
- **Ladders**: every `Ladder` decoration (in any zone) can be climbed: press
  up to grab it, jump or step sideways to let go. Ladders use no stamina
  (`ladder_speed` on the player); stack them for a taller one.
- **Steam vent** (`U`): a column of steam from the vent up to the ceiling
  above it carries the cat upwards (`updraft_speed` on the player); it
  hovers at the top and can step off sideways.

Barn mechanics:

- **Hay bale** (`B`, 2x2 cells): the cat pushes it by walking into it on the
  ground; it falls off ledges and can be stood on, but not clung to (no
  wall climbing or wall jumping off bales). Weighs 1 on a hoist.
- **Strapped bales** (`T`, 2x4 cells): two bales strapped together. They
  can't be pushed and weigh 2 on a hoist.
- **Hoist** (`H`): runs of `H` cells are platforms, linked in pairs left to
  right on a rope over pulleys. The heavier platform sinks and raises the
  other by the same amount; balanced, they stay put. The cat weighs 1, and
  everything piled up counts (the cat on a bale on a platform is 2). Each
  travels as far as the open cells below it and above its partner allow.

Rooftop mechanics:

- **Slopes** (`/` and `\`): 45-degree roofs, too steep to stand on (the
  cat can't stand on anything steeper than `max_floor_degrees`, 40). The
  cat slides down; it can jump while sliding (pushed away from the slope)
  but can't wall climb or wall jump off one.
- **Crumbling tile** (`X`): solid until the cat lands on it, then shakes,
  falls away and grows back a few seconds later. Not remembered as safe
  ground.
- **Wind** (`wind left|right steady|gust x0 y0 x1 y1` in the decor file):
  steady wind always pushes; gusts are calm, then blow leaves as a warning,
  then push hard for a couple of seconds. Standing still, the cat drifts;
  wind pushes less on the ground (`wind_ground_factor`).

Park mechanics:

- **Bouncers** (`M` mushroom, `J` trampoline; 2 cells wide): land on one to
  be launched up (a trampoline higher). It's a one-way platform, so the cat
  can jump up through it from below.
- **Fountain jet** (`Y`): a nozzle whose water column pulses on and off;
  while it's on, touching it tosses the cat high.
- **Pond**: deep water (`~`) like the Sewer's, with **lily pads** (`L`) that
  float on it and sink a moment after the cat lands, then bob back up.

Dark Forest mechanics:

- **Thorn wall** (`Z`) and **pressure root** (`O`): while the cat stands on
  a root, the nearest thorn wall sinks into the ground (put solid ground
  under it at least as deep as the wall is tall). When the cat steps off
  it stays open for 1.2 s, then grows back; growing up through the cat
  hurts it. The closed wall just blocks.
- **Bees** (`bees left|right|up|down x y length [interval]` in the decor
  file): a nest that shakes, then sends out a swarm that flies `length`
  cells in a straight line and disperses. A swarm hurts like a hazard (a
  heart, back to safe ground).

`tools/configure_project.gd` rewrites the project settings and input map.
`tools/build_cat_frames.gd` rebuilds the cat's animations from the sheets in
`assets/sprites/player/` (run it after adding or replacing a sheet):

```
godot --headless --script res://tools/build_cat_frames.gd               # Sam
godot --headless --script res://tools/build_cat_frames.gd -- --tuxedo   # Rosie (sheets in tuxedo/)
```

## World and portals

Rooms link through **portals**: openings in a room's outer edge (a run of
open cells along its map's top, bottom, left or right border; corners never
count, soft blocks close an edge). Each is named by its side and where its
run starts: `N<col>` top, `S<col>` bottom, `W<row>` left, `E<row>` right
(e.g. `E12`). When the cat's middle passes out through one, the screen
fades quickly to black (0.12 s out, 0.15 s back) and it carries on from the
matching spot in the portal it leads to, moving as it was; coming up through
a floor opening, it hops onto the floor beside it.

The world is a grid of **world cells** (about a quarter of a screen each),
and the map is drawn from it. Each room is a box of its own on that grid, at
a position and of a size in cells, set in `tools/world/world.json` (this is
the test world's, `test_world.json`):

```
{
  "rooms": {"test_world_hub": {"name": "Living room", "zone": "house", "pos": [0, 0], "size": [4, 2]}, ...},
  "links": [["test_world_down:E18", "test_world_west:W18"]]
}
```

`size` can be left out: it's then worked out from the room's size in tiles
(10 x 11.5 tiles to a cell, so a one-screen room is 4x2). A box needn't be
true to its room, so a big room can be drawn small: world coordinates only
place rooms and their portals on the map and link them; inside a room, it's
tiles (the cat comes out of a portal at the matching spot in the next
room's opening, whatever the boxes' sizes). Each portal sits on its box's
edge at the same relative spot as in the room, in whole cells. It links by
itself to the facing portal of the next room that way: the nearest box
beyond that edge that its span reaches, if it has a facing portal lined up
with it; a nearer box in the way with nothing facing blocks it. `links`
pair two portals both ways instead, wherever they are.

`python3 tools/world.py build` works all that out from the world file and
the room maps and writes `data/world.json`, which the game reads
(`WorldData`); `python3 tools/world.py check` runs a self-test of the rules
and lists problems (boxes overlapping, two portals squeezed into one spot on
a box, portals leading nowhere, bad links) and whether `data/world.json` is
stale. **After changing a room's map or the world file, rebake the room and
rebuild the world**; the tests check both.

`python3 tools/world_editor.py` opens a visual editor in the browser
(standard library only). Its other tabs edit quests, characters and what's put in
rooms (see NPCs and quests, below). On the World tab: rooms as boxes on the world grid, their maps drawn
stretched to fit. Drag a room to move it, the white corner of the selected
one to resize its box (both snap to cells), the background to pan; scroll to
zoom; arrow keys nudge. Every link is a line between its two portals (green
where it links by itself, blue dashed where set by hand); a red portal leads
nowhere. Click a portal to see where it goes and point it elsewhere. Rooms
not yet in the world are listed, to add. Save writes the world file and
rebuilds `data/world.json`.

The map (`MapScreen`) shows while paused, drawn from the world grid: each
room the cat has been in (`GameState.visited_rooms`) as its own box, filled
in its zone's colour and outlined with a gap at each portal, and each link as
a line from portal to portal (a short stub where it leads somewhere not yet
visited). The lines run round the rooms, never across them: `world.py build`
routes each link through the gaps between the boxes (straight runs and square
bends, leaving and entering each portal straight, few bends, off other links'
stretches where there's room) against every room, visited or not, so they
don't move as the map fills in, and stores the route in `data/world.json`.
Where two lines cross, one goes under the other with a gap either side: the
fainter one, or else the up-and-down one. A link with no way round (boxes
packed too tight) is a straight line, dashed where it's over a room. The
cat's room is brighter, and the cat blinks at the same relative spot in its
box as in the room. It opens centred on the cat; the right stick, I / J / K /
L or dragging with the mouse pan, LT / RT, - / + or the mouse wheel zoom.
The zoom is smooth, anywhere from 8 to 32 px per world cell (it opens at 24):
held, the triggers zoom faster the further they're pulled and - / + zoom
steadily; a wheel notch or a press of - / + nudges it, easing in; a pinch
follows the fingers. With the debug controls on, unvisited rooms show
faintly too. At the bottom is a small menu, worked like the title screen's
(`MenuList`, shared by both): **Continue** (or Start again) goes back to the
game, **Options** opens the settings, and **Exit** returns to the title screen.

Behind each portal, the baker paints a portal wallpaper, darkest at the
opening. In House rooms: for openings in the sides, `PortalSide` (left) and
`PortalSideRight` (right), two tiles in: a see-through shadow, deepest at
the opening and thinning pixel by pixel, laid (in the `PortalShade` layer)
over whatever wallpaper the room has there (the edge column gets the
nearest), so the room's own walls fade into a dim hallway; for those in the floor, `PortalFloor` (a stairwell going
down), two tiles in; and for those in the ceiling, `PortalCeiling` (a loft
hatch's rafters), three tiles in. The basement
and the park have side shadows, and the basement a ceiling. Other zones will get theirs (ZONE_ART
"portals" in the baker: the paper for each side and how far in it reaches;
the art in `PORTAL_DEPTHS` in the zone's art script).

In the Test World, the ladder just right of spawn beside the sofa leads to the
first platform. Hold up to climb, release to hang, and step right at the top.

The test world (`test_world_*`, Testing → Test World on the title screen) has a hub
with two openings on the left (both to the west room, to two different
portals), two on the right (to two different rooms), one up through the
ceiling and one down through a pit, plus a link set by hand from the bottom
room's right side to the west room's left. Four more rooms make a loop
whose doors only partly line up, on the world grid and in the rooms' tiles:
the kitchen (off the hall below; a wide archway on into the small pantry),
the pantry (up through its ceiling into the stairwell), the tall back
stairwell (both passages east of the hub come into it at different heights)
and the attic (over the stairwell, and back west into the study above the
hub). Every room is furnished; every room but the hub has enemies (the
house's types, all normal for now, kept clear of the spawn points by
SpawnRules; placed with `enemy` lines in the decor files) and some have toy bricks and cacti. The kitchen
has the Double Jump shrine (AbilityShrine: a feather glowing over a carved
pedestal, placed with a `shrine` line; taking it shows the AbilityBanner,
holding the game still until a press), and the attic is past two ledges
only a double jump reaches: the stairwell's top shelf and the study's
right-hand ledge. Pounce Slam's shrine is in the attic, and opens the cellar
(a basement room) under the kitchen; Thick Coat's is in the study, and opens
the walled garden (a park room) past the brambles in the music room.

## Web build and deploying it

The game builds for the web with the "Web" preset (`export_presets.cfg`):
single-threaded, so it runs on any host without special headers, and on the
Compatibility renderer (the only one browsers run; the project setting
`rendering/renderer/rendering_method.web` picks it, desktop keeps Mobile).
`tools/export_web.sh` exports it to `web/`, first bumping the version's last
number (`application/config/version` in `project.godot`, shown on the title
screen under the logo: 0.1.00, 0.1.01, ...; `--no-bump` rebuilds the same
version; commit `project.godot` with the build) (`GODOT=/path/to/godot` if
`godot` isn't on the PATH; Godot's export templates for this version must be
installed: in the editor, Editor > Manage Export Templates). The build is
committed: about 43 MB, nearly all of it the engine (`index.wasm`), which
only changes with a new Godot version. `web/.gdignore` keeps Godot from
importing it.

After exporting, the script also fixes up the page for phones: its viewport
tag fills the whole screen (`viewport-fit=cover`, so iOS in landscape
leaves no gap round the notch), and `tools/web/head.html` goes at the end of
its `<head>`: iOS web app tags (full screen from the Home Screen, a
see-through status bar), CSS pinning the page to the screen so it can't be
left scrolled down after turning the phone (the gap at the top), and a
script scrolling it back to the top on a turn or resize.

`tools/web/.htaccess` is copied into the build: on an Apache host it tells
browsers (mobile ones especially, which otherwise keep an old build for
days) to check for a new build every time the page loads (`Cache-Control:
no-cache` on the page and the game's files; unchanged files come back as a
quick 304), and gives `.wasm` its proper type. Icons cache for a day. It
also sends the cross-origin isolation headers Godot's web builds want
(`Cross-Origin-Opener-Policy: same-origin`, `Cross-Origin-Embedder-Policy:
require-corp`). The deploy replaces any `.htaccess` already in the site's
folder, so anything else the host needs there goes in this file.

Changes to `web/` or the deployment workflow publish the committed build
to the folder selected by the branch. Manual runs use the selected branch
too. A missing directory secret stops the upload.

| Branch | Directory secret |
| --- | --- |
| `main` | `SFTP_REMOTE_DIR` |
| `claude` | `SFTP_REMOTE_DIR_CLAUDE` |
| [`Astra`](https://www.onemonkeyway.com/catastrophe/astra/) | `SFTP_REMOTE_DIR_ASTRA` |

`.github/workflows/deploy-web.yml` uploads the folder to the website over
SFTP (with lftp; it adds and replaces files, never deletes any). It can also
be run by hand from the Actions tab. Its login lives only in the
repository's secrets (Settings > Secrets and variables > Actions), never in
the repo: `SFTP_HOST`, `SFTP_USER`, `SFTP_KEY` (a private SSH key, best) or
`SFTP_PASSWORD`, the directory secrets above, and
optionally `SFTP_PORT` and `SFTP_KNOWN_HOSTS` (the server's host key line,
from `ssh-keyscan -p <port> <host>`; without it the key the server offers at
deploy time is trusted). A dedicated SFTP account limited to the site's
folder is safest. The host should serve `.wasm` files as `application/wasm`
(most do).

## Tests

`tools/run_tests.sh` runs the suites, all of them or in part (set `GODOT` to
the Godot binary if it isn't `godot` on your PATH):

The tests run unthrottled (`--fixed-fps 60`): every frame is exactly 1/60 s of
game time, and frames run as fast as the CPU allows instead of at wall-clock
speed, so all three suites take about 20 s (about 15 minutes at wall-clock
speed). Anything timed in the game must use game time,
`GameState.game_time()` (or frames, timers and tweens), never the real clock
(`Time.get_ticks_msec()`), or it falls out of step. Set `TEST_REALTIME=1` to
run at wall-clock speed now and then, as a check.

`run_tests.sh` fails a run that hits a script error part way through (it stops a section dead, so its remaining checks never run), and stops a run as soon as Godot reports a test script that fails to
load (a parse error leaves the test scene idling), instead of waiting out
`TEST_TIMEOUT`.

```
tools/run_tests.sh                   # everything: ai, smoke and gallery
tools/run_tests.sh ai bat ghost      # some sections of one suite
tools/run_tests.sh smoke core sewer
tools/run_tests.sh ai --list         # a suite's sections
```

- **ai** (`tests/ai_test.tscn`): enemy behaviours in the AI arena, a section
  per enemy type (`slime` ... `imp`) plus `controls` (the debug controls).
  Each section switches the arena to its type and stands alone.
- **smoke** (`tests/smoke_test.tscn`): a scripted playtest; `core` (the cat's
  moves and combat in the house test room), one section per zone's mechanics
  (`basement` ... `dark_forest`), `rooms` (test room switching), `camera`, `title` (the title screen), `world` (portals between the test world's rooms, and the map), `test_world` (what's in those rooms: enemies, hazards, doors that only partly line up, the Double Jump ledges and shrine, including a check for orphan nodes when the ability banner opens), `touch` (the touch controls), `stick` (analog movement), `prop_tops` (standing on furniture), `bindings` (control customization) `saves` (cat beds, saved games, dying on Hard, the title's slots), `abilities` (Pounce Slam, Thick Coat and the rooms they open), `travel` (the bed's menu, the fast travel map and its switches), `sun` (healing beams), `quests`, `quest_types`, `quest_sim` (the editor's simulator against the game) and `intro` (the introduction, played through by the buttons alone). All but `intro` run in the test world. A full run, or any smoke run, first checks both worlds and their quests.
- **gallery** (`tests/gallery_test.tscn`): every creature in the pack is
  placed in the house test room's gallery, animates and can be defeated (a
  quick check that the whole pack loads; behaviours are the ai suite's job).
- `godot --headless res://tests/verify_bestiary.tscn`: every BESTIARY creature
  imports.

Skip all test suites when the game is unchanged, including before pushing
documentation or instructions. For game changes, run targeted sections
during development and the full suite before pushing.

Run directly, a suite takes section names after `--`
(`godot --headless res://tests/ai_test.tscn -- bat`).

## Enemy AI

An enemy the cat hits is knocked away from the cat (not from its scratch, which reaches out in front of it, so an enemy up close isn't shoved the wrong way).

When the cat dies, every enemy forgets it (`EnemyAI.forget_cat`): chases, wind-ups and memories of having seen it end, and a dead cat can't be seen, so nothing goes after it again until it's back in sight.

Test Rooms on the title screen starts in the AI arena (`tools/rooms/test_arena`) for now: a papered
hall with steps, platforms, a pillar, a low ceiling and a spiked pit. It
spawns one of each subtype of an enemy type (BESTIARY creatures grouped by
the first part of their id); F5 respawns them, F6 cycles the rank they
spawn at and F7 / Shift+F7 changes type, and with the debug controls on Left
Trigger adds another set, the D-pad changes type (left / right) and rank (up /
down), L3 / F12 switches the spawn points between the floor ("A" cells in the
room map) and the platforms ("Q" cells, one platform per subtype, lowest
first), and Right Trigger clears them all. Bosses (the 48 px creatures) are left out
until the boss pass.

Each type's behaviour is an `EnemyAI` (`scripts/enemies/ai/`), listed in
`BestiaryEnemy.AI_SCRIPTS`; types without one keep the plain walk / fly /
stand movement. Ranks scale stats (`Enemy.RANK_HEALTH`, `RANK_SPEED`,
`RANK_DAMAGE`): elite has double health and is a little faster; ultra has
triple health, is faster still and does double damage. A type can have its
own rank table instead (`EnemyAI.use_rank_table`), with an ability rate that
shortens its cooldowns and wind-ups.

| Type | Subtypes |
|---|---|
| Slimes (`slime_ai.gd`) | slime_green hops about and toward a cat within ~5 tiles, crouching to lunge every few seconds; slime_blood is quicker with bigger hops, sees further, lunges more often and further, and jumps onto ledges to follow; slime_void is slow and hard to knock back, sinks into the floor when the cat is near, slides under it as a dark patch and bursts up under or beside the cat (it can't be hit while under) |
| Oozes (`ooze_ai.gd`) | ooze_rot creeps slowly along floors, up walls and across ceilings (it turns back at hazards), drops onto a cat walking underneath a ceiling, and leaves a fading trail of rot that stings for half a heart; ooze_brine creeps along the floor keeping about 5 tiles from the cat, shows its bump and spits a glob of brine in an arc (1 heart on a direct hit) that leaves a slowing puddle. Ranks: 2 health (4 for elite and ultra), elite 20% faster, ultra 40% faster with abilities 40% faster |
| Cube (`cube_ai.gd`) | cube_gel (drawn at double size, so the cat fits inside) sits still until it sees the cat (about 8 tiles), then slides slowly after it; knockback barely moves it and the cat can stand on its top. Touching its sides gets the cat engulfed: half a heart at once and half a heart every 0.5 s while held (1.5 s; 3 s elite; 6 s ultra), each jump or attack press taking 0.1 s off, then it's spat out upward. For 1.5 s after the cat hits it (and just after it spits the cat out), its sides can't engulf; it's translucent meanwhile, pulsing faster and faster over the last 0.6 s. With the cat close it swells over 1.5 s (with a charging aura), then slams down over 2 tiles in front; a cat caught by the slam is dragged inside and engulfed as usual. A pounce on its top does double damage. Ranks: 4 / 6 / 6 health; ultra moves 50% faster and never stops chasing once engaged |
| Bat (`bat_ai.gd`) | Bats fly through one-way platforms and bite on touch. bat_brown hangs asleep, upside down, from the ceiling (or a platform's underside) above where it spawns; with the cat within 7 tiles across and in view it drops off and flutters toward it on a jittery path, and every few seconds winds up for 1 s (a charging aura) and dives at the cat, then rises back up; it flies home to sleep after 4 s without seeing the cat. 2 health. bat_void is always awake and circling; with the cat within about 9 tiles across (at any height) and in view, it winds up a teleport for 1.2 s with a dark purple aura while a swirling dark purple shader (`void_swirl.gdshader`) marks where it'll appear: the swirl starts on the line between the cat and the bat (or, if that's blocked, at the free spot nearest the bat), chases the cat for 1.0 s, never more than a shrinking distance from it (from `portal_start` down to `portal_close` px) but free to swing round as the cat moves, then stays put and thickens; it vanishes in a puff, appears in the swirl, hovers 0.3 s as a warning (a violet aura), then darts straight at the cat for up to 2 s. Its bite costs a heart and 25 energy (half the starting energy) and ends the dart. A dart into a surface first stuns it for 2 s: it drops, harmless, and takes double damage. 3 health. Ranks: elite and ultra move 50% faster with double health; an ultra's bites heal it 1 health |
| Ghost (`ghost_ai.gd`) | Ghosts float through terrain and over hazards, notice the cat within 2/3 of the screen's width (430 px), and chill on touch (1 heart). ghost_pale follows at a moderate pace, half speed while the cat faces it; every 5-7 s it flickers out over 0.5 s, stays gone 1-3 s (still drifting after the cat), then fades back in over 0.5 s, and can't hit or be hit while fading or gone; 2 health. ghost_void follows slowly; with the cat in reach it stops and winds up for 2 s while a rippling purple disc (`ghost_ripple.gdshader`) spreads out from it over 0.2 s to show the whole blast area (64 px round it), then a ring of purple flame (`ghost_flame_ring.gdshader`) races out across it, and the ring is the hitbox (1 heart); 3 health. Ranks: health ×1/×2/×3. ghost_pale: elite 25% faster, gone 2-4 s; ultra 50% faster, unslowed by the cat's gaze. ghost_void: elite 25% faster, blast 25% bigger; ultra 50% faster, 1 s wind-up, blast 25% smaller |
| Wisp (`wisp_ai.gd`) | Wisps fly (through one-way platforms) and notice a cat within about 10 tiles that they can see. wisp_arcane drifts in a lazy figure-eight, backs off from a cat that comes close, and every 3 s charges up (an aura) and fires a slow, gently homing orb (`ArcaneOrb`, half a heart) that a scratch pops and that fizzles after 2 s; 2 health. wisp_ember drifts toward the cat and, close, flares for 1 s at a quarter speed (an aura, and an orange telegraph spreading out to the blast's 32 px reach; harmless to touch meanwhile), then bursts (`AreaBlast`, 2 hearts) and dies (it starts flaring with the cat within 1.08× the blast's reach), flinging embers (`EmberSpark`) that sit on the floor for 3 s and sting for half a heart; killed first, it doesn't burst; 1 health. Ranks: arcane elite follows slowly, 4 health, orbs 50% faster; ultra follows slowly, 6 health, orbs last until popped or it dies, casts twice as fast, at most 8 orbs. Ember elite 50% faster, blast 50% bigger, 4 health; ultra 150% faster and not slowed while flaring, 2 health, survives its bursts (dims for 1 s, then can flare again) |
| Spider (`spider_ai.gd`) | spider_black hangs on a silk thread from the ceiling or a platform's underside; with the cat within 40 px across below it (in view) it drops to the cat's height, bites (1 heart), and climbs back; a hit sets it swinging, and a hit on the way down calls the attack off (it climbs back up, harmless); 3 health. spider_venom crawls floors and up walls toward the cat (without a cat to chase it climbs back down to a floor and paces near home); from a few tiles off it crouches 0.6 s (a green aura) and leaps; its bite is half a heart plus poison (`Player.poison`: two half-heart ticks over 3 s that ignore invulnerability, the cat tinted green; a new bite starts it over); every 4-6 s it spits a web blob (`WebBlob`) that leaves a cobweb wherever it lands, there until scratched; 3 health. Ranks: black elite drops 50% faster, 4 health; ultra steers toward the cat as it drops (up to 20 degrees), 6 health. Venom elite 50% faster and crawls ceilings, 5 health; ultra crawls ceilings, leaps from 7 tiles instead of 4, spits 2-3 blobs round the cat, 6 health |
| Beetle (`beetle_ai.gd`) | Beetles crawl on the wallpaper (top-down, as drawn), only where it shows (`WallMap`: wallpaper with no ground or platform in front, not windows), turning to face their way, behind the cat. beetle_iron crawls a set path (`path loop|pingpong x0 y0 x1 y1 ...` in a room's decor file, a `BeetlePath`; with none near it paces 3 tiles either way), can't be hurt (`Enemy.immune`: hits clang off it, so a downward scratch pogos off it), and touching it is like a hazard (half a heart, back to safe ground); elite 75% faster, ultra 150% faster. beetle_venom potters about near home until the cat is within 20 tiles, then crawls closer; within 4 tiles it turns its back and sprays a cloud of gas (`VenomCloud`) every 3 s that lingers 2 s and poisons like spider_venom's bite; 3 health (×2/×3 by rank); elite's cloud lingers 4 s and it sprays every 2 s; ultra twice as fast, cloud 4 s, sprays every 1 s |
| Rat (`rat_ai.gd`) | Rats scurry back and forth within 4 tiles of home, stopping to sniff, never running off an edge. A hit from the cat stuns a rat for 0.35 s (times the cat's `stun_length`, 100% by default): it pulses gently in size and brightness, and is harmless to touch. rat_grey: a cat within 6 tiles in view and it dashes in to bite, runs off 3 tiles (never off an edge), pauses, then comes back; 2 health. rat_plague chases the cat, off edges and up to 4 tiles up; its bite makes the cat sick (`GameState.sicken`: no energy refill for 3 s, the energy bar greyed green); dying, it bursts into a cloud of flies (`FlyCloud`) that stings anything in it every 0.75 s for 2 s (the cat half a heart, enemies 1); 3 health. Ranks: grey elite follows off edges and jumps 3 tiles, 4 health; ultra 20% faster, jumps 6 tiles, 6 health. Plague elite 50% faster, jumps 6 tiles, 6 health; ultra 60% faster, jumps 6 tiles, 8 health |
| Grub (`grub_ai.gd`) | Grubs crawl slowly (12 px/s) along any surface, round corners, up walls and across ceilings, turning back at hazards; one that's heading toward the cat with it in view within 8 tiles rushes at 3× its base pace, slowing back down as soon as the cat isn't ahead of it, in view and near enough (15% further off). grub_pale: half a heart on touch; 3 health. grub_rot: the same, and every 2.5-3.5 s leaves a cat-sized puddle of rot on its surface (`RotPuddle`, 4 s) that slows the cat and stings half a heart a second (`Player.sting`: a damage tick, a red flash and shudder, then 0.4 s of immunity), bristling with bright green spikes; dying, it leaves a trap puddle on the floor below that grows to twice the size over 2 s, lasts 4 s in all, slows the cat and stops it jumping (`Player.enter_trap`; trying to jump plays a flash and an aborted jump); 2 health. Ranks: pale elite 6 health, sees 12 tiles, rushes at 6×; ultra 8 health, 50% faster, rushes at 9×, 1 heart on touch. Rot elite 4 health, trap grows in 1 s, lasts 5 s and stings; ultra 6 health, grows in 0.5 s, lasts 6 s and stings |
| Snake (`snake_ai.gd`) | Snakes sit coiled, swaying, and slither slowly toward a cat in view within 8 tiles (never off an edge); with it about 3 tiles in front they rattle 0.5 s (an aura), then attack. snake_venom strikes forward 2 tiles and snaps back; its bite poisons like spider_venom's; 3 health. snake_void notices the cat from 16 tiles and casts with it up to 12 tiles in front, firing 4 void orbs (`VoidOrb`) over 1 s, each straight at where the cat is, half a heart each, lasting 3 s or until they hit a surface; 4 health. Ranks: venom elite 6 health, strikes 50% faster; ultra 8 health, strikes 50% faster, reaching 3 tiles, twice in a row (the second on from the first) before snapping back. Void elite 6 health, orbs 2.25× as fast, resting twice as long between casts (3 s); ultra 8 health, 6 orbs in the same second, bouncing off terrain and lasting 4 s. Each type's sight and reach scale by rank with `range_scale` (1× for now) |
| Hand (`hand_ai.gd`) | Hands hide with only their fingertips showing (the rest clipped away behind the surface by the sprite shader's `clip_mode`), and can't be hit hidden. hand_flesh hangs in the ceiling or one-way platform above it; with the cat within 3 tiles across below and in view (one-way platforms block its view) it drops and scuttles after it (60 px/s), climbs on its back (each riding hand slows the cat 25%) and stings half a heart every 2 s. A jump or an up-scratch throws it off, stunned 1 s and taking double damage; losing the cat for 3 s it goes back and climbs into hiding. 3 health. hand_grave lies buried in the floor or a platform; a cat walking over or beside it (within 30 px across) gets its leg grabbed: pinned up to 1.5 s, half a heart every 0.5 s, freed at once by a jump or a scratch; then it sinks out of sight for 1.5 s before its fingertips poke back up and it can grab again. A cat in view up to 190 px (about 12 tiles) above it, within 30 px across, makes it rise (hittable), staying up while the cat's there and 0.6 s after. Only hittable while up. 2 health. Ranks: flesh elite 50% faster, 6 health; ultra twice as fast, 6 health, two jumps or up-scratches to throw off. Grave elite 4 health; ultra can't be hurt, rises at a cat coming down on it (so a downward scratch pogos off it), and any hit sends it under, dazed and out of sight, for 4 s |
| Crow (`crow_ai.gd`) | crow_black perches on the ground, hopping and pecking; a cat within 6 tiles in view (or hitting it) makes it caw, and every perched crow_black within 30 tiles takes off into the murder, circling over the cat (flying through terrain). One crow at a time swoops at the cat, at least 0.5 s apart, pecking half a heart (its touch hurts only while swooping) and flying back up; hit mid-swoop it breaks off. With the cat dead or 30+ tiles away they settle on the ground under them. 1 health; elite 2, ultra 4. crow_plague flies back and forth in a straight line, turning at walls or anything it catches on (40 px/s; elite 80, ultra 120), leaving a trail of plague cloud (`PlagueCloud`, gone after 2 s) that locks the cat's stamina out for 2 s: the cat is tinted the cloud's olive, the stamina bar is hatched red, and a move that needs stamina flashes the cat red and plays the start of the move instead. Harmless to touch; 4 health |
| Skull (`skull_ai.gd`) | skull_ember (the pinball): bobs in place; seeing the cat within 8 tiles it winds up 0.5 s (orange aura) and launches straight at it (160 px/s), trailing fire (`FireTrail`, just for show), ricocheting off whatever it hits, one-way platforms included (from above or below), 3 times (each leg of the flight giving up after 1.5 s), then floats dazed and dimmed for 1.5 s. 1 heart on touch. Scratched mid-flight it's batted away along the scratch (forward, up or down; a special sends it straight away from the cat) at 280 px/s, harmless to the cat, 2 damage to each enemy it hits, until it hits a wall, then it's dazed. 4 health. skull_void: drifts in place until the cat's within 20 tiles (no line of sight needed), then drifts slowly after it (20 px/s) through terrain, pausing 2 s every 8-10 s. Engaged, its aura (`VoidAura`, an undulating purple cloud 32 px round it) is off 2 s, then on 4 s / off 2 s, stinging the cat inside half a heart every 0.5 s. Harmless to touch; 2 health. Ranks: ember elite sees 12 tiles, flies 50% faster, drops fire sparks as it flies (one every 0.15 s; each falls and burns 1.5 s on the floor, half a heart; `EmberSpark`), 6 health; ultra flies 50% faster, turns at the cat at every ricochet and never stops (until the cat's 24 tiles off), nothing hurts it, but any hit bats it until it hits a wall or an enemy, where it bursts into a fireball 48 px round (2 hearts to the cat, 3 damage to enemies) and dies. Void elite 50% faster, 4 health; ultra twice as fast, never pauses, 6 health |
| Skeleton (`skeleton_ai.gd`) | Skeletons walk the ground, turning at walls and edges, harmless to touch. They never walk off an edge but can be knocked off one (knocked past the point of balance they topple off), and a fall of more than a tile costs 1 health per 2 tiles fallen, rounded up. skeleton_bone paces its whole platform, end to end; seeing the cat within 8 tiles it walks up to it (42 px/s; it never drops off an edge or jumps to reach it, waiting at the edge instead), winds up 0.5 s (orange aura) and swings (1 heart). Killed, it collapses into a bonepile_bone of its rank where it fell, flagged `former_skeleton` (for mechanics to come). 3 health. skeleton_cursed takes notice of the cat only with a clear line from its head to the cat (no walls or one-way platforms between), then keeps its distance (backing off a cat within 4 tiles, closing on one past 8, never off an edge) and throws a femur boomerang (`BoneShot`, from shin height) straight at the cat (up or down at it, if it's higher or lower): out past the cat and back the same way, through anything, half a heart each way. 3 health. Ranks: bone elite 4 health, 25% faster, lunges 2 tiles into its swing; ultra 6 health, 50% faster, lunges 3 tiles, 0.25 s wind-up. Cursed elite 4 health, 2 bones out at once (the 2nd thrown as the 1st turns back), bones 25% faster; ultra 6 health, 3 out at once (a third of a flight apart), bones 25% faster and homing on the cat's height on the way back. A skeleton raised by a bonepile_grave climbs out of the ground over 0.6 s and crumbles away when killed |
| Bonepile (`bonepile_ai.gd`) | Bonepiles sit still, harmless to touch. bonepile_bone lies there like any heap until the cat is within 5 tiles and in view; then its skull rises and it lobs bones at the cat in arcs (`BoneShot`, half a heart) every 2 s, sinking back down with the cat 7+ tiles away or out of view 2 s. 2 health. bonepile_grave: with the cat within 10 tiles it rattles (0.6 s, violet aura) and raises a skeleton_bone out of the ground beside it (by turns either side, where there's floor) every 4 s, up to 2; at its cap it throws a bone at the cat instead. 10 health. Ranks: bone elite 4 health, 2 bones in a spread every 1.5 s; ultra 6 health, 3 every 1 s. Grave elite 15 health, cap 3, 25% of raisings skeleton_cursed; ultra 20 health, cap 6, 50% skeleton_cursed, raising faster the fewer it has out (1 s for its first, slowing evenly to 3 s for its 6th, then a bone every 3 s at its cap) (they're raised at normal rank) |
| Shade (`shade_ai.gd`) | Shades float and pass through terrain. shade_void (the hexer): keeps about 6 tiles from a cat it's seen (in view within 10 tiles; it remembers it 4 s), and every 4 s with the cat in view winds up 1 s (violet aura) and throws a slow, gently homing curse bolt (`CurseBolt`, 40 px/s, through terrain, gone after 5 s; a scratch pops it). No damage: it curses the cat (`Player.curse`), swapping every left / right input for 2 s (walking, facing, dashing, wall jumps), the cat tinted violet with swirls over its head; a cursed cat shrugs off another bolt. Harmless to touch; 3 health. shade_blood (the echo): sees the cat within 8 tiles in view, then follows its exact path 2 s behind, a red tether showing the whole path between them (a soft-edged ribbon of red cloud: a `Line2D` along the path resampled every 4 px, drawn with `shaders/blood_tether.gdshader`, whose cloud is fixed in the world so it drifts slowly rather than jittering, rebuilt each frame drawn from where the shade and the cat are); with the cat still (moved under 2 px in 0.25 s) it closes the gap at 1.5x speed, easing into and out of the speed-up (a critically damped spring, about 0.6 s). 1 heart on touch, after which it drops back to 2 s behind; a hit makes it lose the trail for 1 s (it catches up again at up to its closing speed, slowing as it nears its usual delay). It never gives up (only the cat dying ends it). 3 health. Ranks: void elite 4 health, 3 s curse, 60 px/s bolts; ultra 6 health, two bolts in a spread (3 s, 60 px/s), and the curse also swaps up and down for scratching and climbing (jumping, dropping through platforms and pouncing stay as pressed). Blood elite 4 health, 1.5 s behind, closing at 1.75x, dripping blood as it goes (`BloodFall`: a drop every 10 px it goes, falling to the ground below, none over a gap or on top of the last) that leaves a puddle where it lands (`BloodDrop`: dark red with a shimmering top; half a heart, 1.2 s; the falling drop doesn't hurt); ultra can't be hurt (a hit still loses it the trail, and it can be pogoed), closes the gap at 2x speed (1.5 s behind, with the blood trail) |
| Mimic (`mimic_ai.gd`) | Mimics hide as props: while disguised the creature's sprite is hidden and a faceless prop is drawn instead (`PropArt`: a chest, an urn or a headstone), with no name label or health bar; their tell is a twitch every 5-8 s. Hits on the disguise land and wake it. mimic_wood (the chest): with the cat within 3 tiles in view it snaps open and lunges with a bite (1 heart), then hops after the cat for 4 s (1 heart on touch while awake) and settles back into a chest where it stops (1.5 s before it can wake again). 4 health. mimic_grave (the urn): an urn or headstone; with the cat within 3 tiles (or hit) it rises, sprays 3 clods of grave dirt in a fan (`DirtClod`, half a heart each), hops 4-6 tiles away (from the cat, or the other way if blocked) and disguises itself again, resting 2 s before its next ambush. Harmless to touch; 3 health. Ranks: wood elite 6 health, hops 50% faster, chases 6 s; ultra 8 health, twice as fast, chases until it's lost sight of the cat for 1 s. Grave elite 5 health, 5 clods; ultra 6 health, 5 clods, and on disguising itself again it leaves a fake urn where it ambushed (`FakeUrn`, two at most): it never twitches, and bursts into a puff of dirt (1 heart) when the cat touches it |
| Eye (`eye_ai.gd`) | Eyes float, flying through one-way platforms (walls stop them), harmless to touch. eye_blood (the watcher): hovers, sweeping a searchlight cone (8 tiles, 40 degrees, cut short by walls) back and forth, drawn as a pale wash; a cat in it for 0.75 s is spotted: the cone flashes red and it shrieks 1 s, marking with red rings where its reinforcements will come (on the ground 2-3 tiles either side of the cat, or near the eye, or at it), then 2 appear: normal-rank enemies from its pool (`ZonePools`: its own `reinforcements` list if it has one, else its room's zone's, `Room.zone` or a test room's name; the AI arena uses every finished type). Then it rests 10 s (cone dimmed) and won't call again while they're alive. 2 health. eye_void (the beam): notices a cat in view within 20 tiles, keeps 5-8 tiles from it until a wall comes between them for 1 s (platforms don't count); every 3 s it aims a thin violet line at the cat for 1 s (it keeps moving; the line and the eye hold still for the last 0.3 s), then fires a beam along it for 0.6 s (`EyeBeam`: 1 heart, 20 tiles, stopped by walls, not platforms). 3 health. eye_venom: notices the cat the same way, keeps 3-4 tiles from it (70 px/s); every 2 s it aims a 30-degree cone, 96 px long, for 1 s (fixed for the last 0.3 s), then sprays: a cat in it is poisoned, half a heart every 0.5 s for 3 ticks (a new spray restarts it). 3 health. Ranks: blood elite 3 health, 60-degree cone, 3 reinforcements; ultra 4 health (60, 3), its cone follows the cat for 2 s after spotting it, and it calls again while earlier ones are alive. Void elite 5 health, 1 s beam through walls; ultra 6 health, the beam sweeps up to 30 degrees toward the cat (through walls, 1 s). Venom elite 4 health, the spray leaves poison puddles where it hits walls and floors (`VenomPuddle`, 3 s, poisoning a cat that touches one); ultra 5 health, 50% faster (with the puddles) |
| Fungus (`fungus_ai.gd`) | Rooted: each grows on the floor, wall or ceiling nearest where it's put (within about a tile of its middle, floor first), turned to face away from it; its health bar stays upright. In the AI arena each subtype also gets one on a wall and one on a ceiling. fungus_blood (the bramble cap): its touch is a hazard like spikes (1 heart, back to safe ground; the cat's never sent back to a spot touching one), but it can be killed to clear the way; hit, it flinches shut 0.5 s (still a hazard). 4 health. fungus_rot (the puffer): the cat within 3 tiles, or a hit, and it swells 0.5 s and puffs a spore cloud 4 tiles across for 3 s (`SporeCloud`): the cat in it is drowsy, 40% slower (`Player.drowse`, a sleepy blue tint with z's), no damage; then it refills 4 s. Harmless to touch. 3 health. Ranks: blood elite 6 health, throbs 50% bigger for half a second every 3 s (glowing just before); ultra can't be killed (throbs too): a hit makes it a harmless stump for 1 s, and a downward scratch pogos off it. Rot elite 5 health, 5 s cloud; ultra 6 health, and the cat's energy doesn't refill in the cloud |
| Jelly (`jelly_ai.gd`) | Wobble along the ground in small hops (squash, hop, squash, pause), toward a cat in view within 6 tiles, else near home; never off edges. jelly_frost (the urchin): slow, half a heart on touch. Every 5 s frost creeps over it for 0.5 s (icy glow and specks), then it's a spiky ice shell for 2 s and stops: a scratch (side, up or pogo) still lands but stings the cat half a heart back; specials (spin, dash, pounce) don't; touching the shell costs the same. 4 health. jelly_venom (the splitter): its touch is half a heart and poisons like a spider_venom's bite; killed, it splits into 2 half-size jellies (2 health, faster), which split into 2 tiny ones (1 health, faster still): 7 in all. Splits are out of reach for 0.4 s and heal the cat one time in ten. 3 health. Ranks: frost elite 6 health, spiky 3 s of every 5; ultra 8 health (3 of 5), thorns cost a heart, and thawing it shatters into 8 ice shards (`IceShard`, half a heart). Venom elite 4 health, splits into 3 each time (13 in all); ultra 6 health (into 3), its tiny ones leave a 2 s `VenomPuddle` when they pop |
| Imp (`imp_ai.gd`) | Fly, through one-way platforms (walls stop them). imp_ember (the thief): flits about near home; the cat in view within 8 tiles, it winds up (orange glow) and dives: reaching the cat it snatches 25 energy (no damage) and stops the cat's energy refilling for 4 s, or bites for 1 heart if there's no energy to take. It flees with the energy glowing in its claws: killed within 4 s it drops an `EnergyOrb` that gives it back; after that it's gone, and the imp flies home and comes back for more. 3 health. imp_void (the trickster): the cat in view within 10 tiles, it hovers 3-5 tiles to one side of it and above, throwing a void spark every 2 s (`ImpShot`, half a heart). Every 6 s it splits off a decoy (at most 1): an identical imp_void that moves and throws too, but its sparks do nothing; one hit pops it, and they all pop when the real one dies. Tells: they blink together, the real one a beat (0.25 s) late; decoys shimmer like a heat haze every 1.5 s; only the real one casts a shadow. Both harmless to touch. 3 health. Ranks: ember elite 4 health, flees 50% faster; ultra 6 health (as fast), flinging fireballs back at the cat as it flees (half a heart). Void elite 4 health, 2 decoys from the start and kept topped up; ultra 5 health, 3 decoys, and hit, it swaps places with one |

The BESTIARY `catalog/`, `gif/`, `sheets/`, `sheets_2x/` and Unity folders
carry a `.gdignore`: they're previews or for other engines, and nothing in the
game uses them. Delete the `.gdignore` if you need one of them imported.
