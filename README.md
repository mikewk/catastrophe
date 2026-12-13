# Cat-astrophe

A 2D metroidvania in Godot 4.7 starring a cat. Abilities gate progress across
seven zones (Alley, Basement, Sewer, House, Barn, Rooftop, Park); combat is a
scratch attack plus energy-powered specials.

## Running

Open the folder in Godot 4.7 and press **F5**. The game currently starts in a
test room containing every mechanic. Controls are listed in the room's
on-screen hint. Through the door on the right is a gallery with one pen for
each of the 53 BESTIARY creatures (two floors; stairs at the far end).

| Action | Controller (Xbox) | Keyboard |
|---|---|---|
| Move | Left stick / D-pad | WASD / arrows |
| Jump | A | Space / Z |
| Scratch (+up, +down in air) | X | J / X |
| Special (25 energy) | Y | K / C |
| Sprint (needs Dash) | B / RT (hold) | Shift / L |
| Pause | Start | Esc |

Specials: **Spin** (press Special), **Pounce** (down + Special in the air),
**Dash attack** (Special while sprinting).

Stamina (yellow bar, shown once Double Jump or Wall Climb is found): a double
jump costs 5, climbing up a wall costs 4 a second, and it comes back at 10 a
second only while standing on the ground. The cat starts with 20. With Dash,
hold Sprint while climbing to go up faster; it costs the same stamina for the
height gained.

Debug keys (debug builds only): **F1** unlock all abilities, **F2** remove
abilities, **F3** refill hearts, energy and stamina.

## Layout

```
assets/          art and audio packs (see assets/README.md)
BESTIARY/        enemy sprite pack; must stay at the project root (see its README)
scenes/          player, enemies, world objects, rooms, UI, main game scene
shaders/         attack effects (claw slash, energy specials, impacts) and enemy hit flash
scripts/
  autoload/      GameState: abilities, hearts, energy, stamina
  combat/        Hitbox / Hurtbox
  player/        cat controller and sprite animation
  enemies/       Enemy base class and BestiaryEnemy (any BESTIARY creature)
  effects/       ShaderBurst: attack effects drawn by a shader on a blank quad
  world/         rooms, soft blocks, spikes, pickups, pulley crates, cobwebs
tools/           project setup, room baking and art generation (tools/art/)
tests/           scripted playtest
```

## Tools

Rooms can be sketched as text maps in `tools/rooms/<name>.txt` (legend at the
top of `tools/bake_room.gd`) and baked into scenes:

```
godot --headless res://tools/bake_room.tscn -- test_room
```

A room can also have `tools/rooms/<name>.decor.txt`, which picks its tileset,
wallpaper and furniture (format at the top of `tools/bake_room.gd`). The house
tiles are drawn at 2x so the furniture is in proportion with the cat; the art
is visual only and collision always comes from the text map.
`tools/build_house_tileset.gd` rebuilds the house tileset after tiles are added
to `assets/tilesets/house/House/`.

Zone art can also be generated. Each zone without an asset pack has a Python
script (Python 3 with Pillow) that draws its ground tiles, one-way platforms,
back walls, soft blocks, hazards, mechanics, props and parallax backgrounds
from a palette and style settings at the top of the file:

| Script | Zone look |
|---|---|
| `tools/art/alley_art.py` | Overcast alley: brick and concrete kerbs, fire-escape grates, cardboard boxes, rusty nails in pit traps and broken glass elsewhere, sky and city skyline |
| `tools/art/basement_art.py` | Dim, dusty basement under bare bulbs: concrete, wooden shelves, cinder block / brick / wood panelling, cardboard boxes, broken jars on floors and glass on walls and ceilings, the pulley crate and cobwebs, dark storage depths |

After changing one (here the basement):

```
python3 tools/art/basement_art.py
godot --headless --import            # picks up new images and scripts
godot --headless --script res://tools/build_zone_tileset.gd -- basement
godot --headless res://tools/bake_room.tscn -- test_basement
```

To review art without Godot, `tools/art/contact_sheet.py <zone> out.png`
lays every image out on one sheet, and `tools/art/preview_room.py <room>
out.png` draws a room from its map and decor file roughly as the baker
paints it. Shared drawing helpers are in `tools/art/pixelkit.py`.

In room maps a hazard (`^`) turns to face away from the ground it touches, so
it can line floors, ceilings and walls. A row of floor hazards with solid
ground at both ends, level with it, counts as a pit trap; in the Alley only
pit traps get rusty nails.

Rooms use a zone with `tileset <zone>` and `background <zone>` in their decor
file; `tools/rooms/test_<zone>.decor.txt` shows every wallpaper and prop. In
debug builds **F4** switches between the test rooms.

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

`tools/configure_project.gd` rewrites the project settings and input map.
`tools/build_cat_frames.gd` rebuilds the cat's animations from the sheets in
`assets/sprites/player/` (run it after adding or replacing a sheet):

```
godot --headless --script res://tools/build_cat_frames.gd
```

## Tests

```
godot --headless res://tests/smoke_test.tscn       # the cat's mechanics
godot --headless res://tests/verify_bestiary.tscn  # every BESTIARY creature imports
godot --headless res://tests/gallery_test.tscn     # the test room's creature gallery
```

The BESTIARY `catalog/`, `gif/`, `sheets/`, `sheets_2x/` and Unity folders
carry a `.gdignore`: they're previews or for other engines, and nothing in the
game uses them. Delete the `.gdignore` if you need one of them imported.
