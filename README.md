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
  world/         rooms, soft blocks, spikes, pickups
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

Zone art can also be generated. `tools/art/alley_art.py` (Python 3 with
Pillow) draws the Alley's ground tiles, fire-escape platforms, back walls,
cardboard soft blocks, hazards (rusty nails in pit traps, broken glass on flat
floors, walls and ceilings), props and parallax backgrounds from a palette and style
settings at the top of the file. After changing it:

```
python3 tools/art/alley_art.py
godot --headless --script res://tools/build_zone_tileset.gd -- alley
godot --headless res://tools/bake_room.tscn -- test_alley
```

In room maps a hazard (`^`) turns to face away from the ground it touches, so
it can line floors, ceilings and walls. A row of floor hazards with solid
ground at both ends, level with it, counts as a pit trap; in the Alley only
pit traps get rusty nails.

Rooms use it with `tileset alley` and `background alley` in their decor file;
`tools/rooms/test_alley.decor.txt` shows every wallpaper and prop. In debug
builds **F4** switches between the test rooms.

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
