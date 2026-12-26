extends Node
## Turns a text map in tools/rooms/<name>.txt into scenes/rooms/<name>.tscn.
##   godot --headless res://tools/bake_room.tscn -- test_room
## (Runs as a scene rather than with --script so autoloads like GameState exist.)
##
## Openings in a map's outer border are portals to other rooms (see
## tools/world.py): after changing a map, run `python3 tools/world.py build`.
##
## Map legend (one character per 16x16 tile):
##   #  solid ground          -  one-way platform
##   S  soft block (Dig)      ^  hazard: faces away from the solid ground it
##                               touches (checked below, above, left, right),
##                               so it can line floors, ceilings and walls
##                               (floor hazards in a pit trap, with solid
##                               ground level at both ends, hurt enemies too)
##   !  hazard that always hurts: the same, but never one that Thick Coat
##      makes harmless (Spikes.PRICKLY: brambles, nettles, cacti). In a zone
##      whose ^ is one of those it has art of its own (the park's broken
##      railings, the house's mirror shards, the dark forest's crystals);
##      elsewhere it's the same as ^
##   K  cracked floor (Pounce Slam): each block of K cells is one stretch of
##      it, drawn with the zone's own floor and smashed all at once. Make it
##      at least 2 cells wide (3 is comfortable) with open cells below. Put
##      one over an opening in the bottom border to gate a way down
##   P  default spawn point (where the room's entered without a portal)
##   R  rat (BESTIARY grey and plague rats, alternating)
##
## Each portal (an opening in the map's border, as tools/world.py finds them)
## also gets a spawn point of its own, "Portal<id>" (PortalW8...): where the
## cat comes back after dying, having come in that way. It's the safe spot
## nearest the opening (by open cells, not through walls): standing on
## ground or a platform at least 3 cells wide, room to stand, 2 cells inside
## the room's edge, and nothing hazardous (hazards, water, cobwebs, bouncers,
## crumbling or floating ground, steam, jets) within 3 cells. A decor
## "spawn" line puts one by hand. The baker warns about any enemy placed
## nearer a spawn point than SpawnRules allows.
##   1-5  ability pickup: 1 Dash, 2 Double Jump, 3 Wall Jump, 4 Wall Climb, 5 Dig,
##        6 Pounce Slam, 7 Thick Coat
##   /  slope rising to the right, \  slope falling to the right: steep
##      45-degree roofs the cat slides down (it can jump while sliding)
##   X  crumbling tile: solid until the cat lands on it, then falls away and
##      grows back a few seconds later
##   M  bouncy mushroom, J  garden trampoline: each run of M (or J) cells
##      along a row is cut into 2-cell bouncers that launch the cat when it
##      lands on them (a trampoline launches higher)
##   Y  fountain jet: a nozzle whose water column pulses up from this cell
##      (as far as the open cells above, up to 8) and tosses the cat up
##   L  lily pad on the water (also counts as water): each run of L cells is
##      one pad; it sinks a set time after the cat first lands (sink_delay in
##      scripts/world/floating_platform.gd, 1 s), then bobs back up
##   Z  thorn wall: each block of Z cells is a wall of thorny vines. It
##      sinks into the ground while the cat stands on a pressure root, so
##      put solid ground under it at least as deep as the wall is tall
##   O  pressure root: holds the nearest thorn wall open while the cat
##      stands on it (the wall closes a moment after the cat steps off)
##   C  pulley crate (Basement Dash gate): a block of C cells is the crate
##      where it rests on the floor. It's hauled up into the shaft of open
##      cells above it, so leave a shaft at least 3 cells tall (the pulley
##      hangs from the top). Harmless; it only blocks.
##   W  cobweb: slows the cat while touching it; a scratch tears it down
##   ~  deep water: a hazard like spikes (cats hate water). Each connected
##      block of ~ (and F) cells is one pool; put solid ground under it
##   F  raft floating on the water (also counts as water): each run of F
##      cells along a row is one raft, a one-way platform that bobs
##   G  sluice gate: each block of G cells is a steel gate, opened for good
##      by a gate valve. It winds up into the ceiling, so put solid ground
##      above it at least as tall as the gate
##   V  gate valve (red): a scratch opens the nearest sluice gate
##   D  drain valve (blue): a scratch drains the nearest pool of water
##   U  steam vent: carries the cat up a column of steam that rises from
##      this cell to the ceiling above it
##   H  hoist platform: each run of H cells along a row is a platform, and
##      platforms are linked in pairs, left to right (1st with 2nd, 3rd with
##      4th...), on a rope over pulleys hanging from the ceiling above each.
##      Weight (the cat, hay bales) on one lowers it and raises the other.
##      Leave open cells below and above each (at least 2 above, for the
##      pulley); that's how far they can travel
##   B  hay bale: blocks of B cells are cut into 2x2 bales the cat can push
##   T  strapped bales: blocks of T cells are cut into 2-wide, 4-tall stacks
##      of two bales strapped together. They can't be pushed and weigh 2 on
##      a hoist (the cat and a plain bale weigh 1)
##   E  bestiary creature slot: slots are filled with every creature in
##      BESTIARY/creatures.json, in the pack's order, bottom row first and left
##      to right, each labelled with its id. Flyers hover above their slot.
##   A  AI arena spawn point: the room gets a MobArena
##      (scripts/world/mob_arena.gd), which puts one of each subtype of the
##      enemy type being tested at these points (F5-F7 to respawn, change
##      rank and change type)
##   Q  AI arena platform spawn point: like A, but the arena's other layout
##      (L3/F12 switches): put each on its own platform, so each subtype gets
##      one. They're filled lowest first, then left to right
## An optional tools/rooms/<name>.hint.txt becomes the room's HUD hint text.
##
## An optional tools/rooms/<name>.decor.txt sets the room's art. One command per
## line, cell coordinates, # starts a comment:
##   tileset house|alley|basement|sewer|barn|rooftop|park|dark_forest
##                                       draw the room with a zone's tiles
##                                       (otherwise the placeholder tiles show)
##   wallpaper <Name> x0 y0 x1 y1        background wallpaper for a block of
##                                       cells, e.g. Damask (house) or
##                                       BrickBack (alley); "none" leaves a
##                                       hole (a window onto the parallax).
##                                       Later lines win
##   ground <Name> x0 y0 x1 y1           solid ground in a block of cells
##                                       drawn with <Name>_<mask>_<v> tiles
##                                       instead of Ground_ (e.g. Carpet in
##                                       the house). Later lines win
##   platform <Name> x0 y0 x1 y1         one-way platforms in a block of
##                                       cells drawn with <Name>_<piece>
##                                       tiles instead of the zone's own
##                                       (e.g. Worktop in the house)
##   background house|alley|basement|sewer|barn|rooftop|park|dark_forest
##                                       parallax layers behind everything
##   wind left|right steady|gust x0 y0 x1 y1
##                                       a wind zone over a block of cells (not
##                                       art, but set here as it overlaps
##                                       other map cells): steady wind always
##                                       blows, gusts come and go
##   bees left|right|up|down x y length [interval]
##                                       a bees' nest at cell (x, y) sending
##                                       out a swarm every `interval` seconds
##                                       (3 if left out) that flies `length`
##                                       cells that way and disperses
##   path loop|pingpong x0 y0 x1 y1 ...  a set path for a beetle_iron on the
##                                       wallpaper, through those cells' middles:
##                                       round and round (loop) or there and
##                                       back (pingpong). The beetle_iron
##                                       nearest the first point follows it
##   enemy <creature id> x y [normal|elite|ultra] [named <foe id>]
##                                       an enemy (any BESTIARY creature) of
##                                       that rank (normal if left out)
##                                       standing on the bottom of cell
##                                       (x, y); a flyer hovers above it, a
##                                       fungus grows on the nearest surface.
##                                       A named one (data/quests.json,
##                                       "foes") never comes back once beaten.
##                                       Once beaten, it's gone until the cat
##                                       rests. Never within its attack
##                                       distance of a cat bed (SpawnRules):
##                                       the room won't bake
##   spawn <portal id> x y               the spawn point for that portal
##                                       (e.g. W8), standing on the bottom of
##                                       cell (x, y), instead of the one the
##                                       baker works out
##   hazard <zone> <Art> x0 y0 x1 y1     draw the hazards in a block of cells
##                                       as another zone's (e.g. park Brambles
##                                       grown in at a window), and have them
##                                       hurt, or not, as those do
##   shrine <ability> x y                an ability shrine (AbilityShrine:
##                                       a token over a pedestal, for
##                                       double_jump, pounce_slam or
##                                       thick_coat) standing on the bottom
##                                       of cell (x, y); gone once the
##                                       ability is found
##   bed x y                             a cat bed (CatBed: a save point),
##                                       its middle at cell x, standing on
##                                       the bottom of cell (x, y); one a
##                                       room at most. It gets a spawn point
##                                       of its own (Bed). After adding or
##                                       moving one in a room of the world,
##                                       run tools/world.py build
##   ambush <id> x y w h                 a fight there's no way out of till it's won
##                                       (Ambush), once a saved game: the block
##                                       of cells it's in, gates not included.
##                                       It starts with the cat 5 cells in
##   shut x y w h                        a gate that drops over one way out of the
##                                       ambush above it (solid ground over the
##                                       gate, at least as tall as it is)
##   wave <n> <creature id> x y [rank]   one of its nth wave (from 1): on the
##                                       bottom of that cell, or, a flyer, at its
##                                       middle. 2 to 4 a wave, the fewer the
##                                       harder they are
##   sun x y                             a healing beam (HealingBeam) standing
##                                       on the bottom of cell (x, y): a shaft
##                                       of sun outdoors, a curtain of light
##                                       indoors, up to the ceiling if it's
##                                       near. Enemies keep off it as they do
##                                       a bed. Keep the floor clear of
##                                       hazards 2 tiles either side
##   npc <id> x y                        an NPC (Npc, data/npcs/<id>.json)
##                                       standing on the bottom of cell (x,
##                                       y). One may have a place in several
##                                       rooms: its data says which it's in.
##                                       Enemies keep off it as they do a bed
##   item <id> x y                       a quest item or upgrade (QuestItem,
##                                       data/quests.json "items")
##   object <id> x y [width]             something to use by pressing up
##                                       (WorldObject, "objects"), over a
##                                       decoration, `width` px wide
##   door <id> x y w h                   a locked door filling those cells
##                                       (QuestDoor, "doors"), that a quest
##                                       opens
##   spot <id> x y w h                   somewhere quests can ask the cat to
##                                       reach (QuestSpot, "spots")
##   breakable <id> x y [dx dy]          something to break (Breakable,
##                                       "breakables"), standing on the bottom
##                                       of cell (x, y), nudged like a
##                                       decoration (to stand on furniture)
##   lesson <id> x y w h                 where a control's shown (Lesson,
##                                       "lessons"). For all of these, run
##                                       tools/world.py build and
##                                       tools/quests.py check after
##   <Asset> x y [dx dy]                 a decoration (drawn at 2x) from the
##                                       zone's art folders, standing on the
##                                       bottom of cell (x, y), nudged by
##                                       (dx, dy) pixels. Ladder decorations
##                                       can be climbed (no stamina); stack
##                                       them to make a taller ladder
##
## House rooms: a Victorian terrace on a sunny morning. House wallpapers are
## Damask, Floral, Dado (the rail on top of the panelling), Panelling,
## KitchenTiles, KitchenBorder, Navy (the study's), Stars (the nursery's),
## Crimson (the long gallery's) and Glasshouse (the conservatory's: panes the
## gardens show through) (PortalSide / PortalSideRight, PortalFloor
## and PortalCeiling go behind portals by themselves); leave holes (wallpaper none) for windows,
## framed by SashWindow, so the back gardens show. Ground is floorboards, or
## Carpet or Quarry tiles with "ground" lines; platforms are bookshelves, or
## Shelf or Worktop with "platform" lines. Props are in
## assets/tilesets/house/Props/ (made by tools/art/house_art.py and
## house_rooms_art.py), including
## Sunbeam, SunbeamShort, Pendant, Sconce and DeskLamp/LampGlow for light,
## and Ladder (a library ladder) to climb. Soft blocks are cardboard boxes;
## floor hazards are toy bricks and wall or ceiling hazards cacti in pots.
##
## Alley rooms: walls with no wallpaper show the parallax sky; alley
## wallpapers are BrickBack, BrickStained, Concrete and Planks. Props are in
## assets/tilesets/alley/Props/ (made by tools/art/alley_art.py). Soft
## blocks are drawn as cardboard boxes. Hazards are broken glass, except in
## pit traps (a run of floor hazards with solid ground at both ends, level
## with it), which are rusty nails.
##
## Basement rooms: walls with no wallpaper show the dark parallax depths;
## basement wallpapers are CinderBlock, Brick and WoodPanel. Props are in
## assets/tilesets/basement/Props/ (made by tools/art/basement_art.py),
## including Bulb, BulbGlow and LightPool for the pools of light under bare
## bulbs. One-way platforms are wooden shelves, soft blocks cardboard boxes,
## floor hazards broken jars and wall or ceiling hazards glass shards.
##
## Sewer rooms: a concrete storm drain lit by glowing slime and fungi. Sewer
## wallpapers are DrainConcrete, MossyConcrete and Culvert; props are in
## assets/tilesets/sewer/Props/ (made by tools/art/sewer_art.py), including
## FungusGlow and SlimeGlow for light. One-way platforms are pipes, soft
## blocks soggy cardboard boxes, and hazards toxic slime (puddles on
## floors, drips on walls and ceilings).
##
## Barn rooms: a working farm at golden hour. Barn wallpapers are RedPlanks
## and HoneyPlanks; leave gaps (open doors, missing boards) where the
## parallax sky and fields should show. Props are in
## assets/tilesets/barn/Props/ (made by tools/art/barn_art.py), including
## Sunbeam (additive; its top is centred, so give it its window's offset),
## Lantern and LanternGlow for light. One-way platforms are
## rafters, soft blocks cardboard boxes and hazards barbed wire.
##
## Rooftop rooms: old terraced roofs at sunset. Rooftop wallpapers are Brick,
## Slates and Render; leave most of the room bare so the sunset city shows.
## Props are in assets/tilesets/rooftop/Props/ (made by
## tools/art/rooftop_art.py). Slopes (/ and \) are drawn as slate roof
## pitches, one-way platforms are gutters, soft blocks cardboard boxes,
## floor hazards hot chimney vents and wall or ceiling hazards sparking wires.
##
## Park rooms: formal gardens on a spring morning. Park wallpapers are
## Hedge, GardenWall and Trellis; leave plenty of sky. Props are in
## assets/tilesets/park/Props/ (made by tools/art/park_art.py), including
## Lamp and LampGlow. One-way platforms are tree branches, soft blocks leaf
## piles, floor hazards stinging nettles and wall or ceiling hazards
## brambles; the pond is deep water (~) with lily pads (L).
##
## Dark Forest rooms: an ancient, overgrown forest at night, moonlit and
## misty. Dark Forest wallpapers are Trunks, Roots and Ruins. Props are in
## assets/tilesets/dark_forest/Props/ (made by tools/art/dark_forest_art.py),
## including Eyes/EyeGlow, Wisp/WispGlow and Mist. One-way platforms are
## old ruin ledges (stable), soft blocks rotten logs, floor hazards sticky
## sap and wall or ceiling hazards brambles.
## Decorations and art are visual only; collision always comes from the map.
##
## The baked scene is a normal Godot scene: it can be edited in the editor
## afterwards, but re-baking overwrites it.

const TILE := 16
const TILESET_PATH := "res://resources/tilesets/placeholder_tileset.tres"
const ATLAS_PATH := "res://assets/tilesets/common/placeholder_tiles.png"
const SOLID := Vector2i(0, 0)
const ONE_WAY := Vector2i(1, 0)
const SLOPE_UP := Vector2i(2, 0)
const SLOPE_DOWN := Vector2i(3, 0)
const ABILITIES := ["dash", "double_jump", "wall_jump", "wall_climb", "dig", "pounce_slam", "thick_coat"]

var _scenes := {
	"S": preload("res://scenes/world/soft_block.tscn"),
	"^": preload("res://scenes/world/spikes.tscn"),
	"!": preload("res://scenes/world/spikes.tscn"),
	"K": preload("res://scenes/world/cracked_floor.tscn"),
	"pickup": preload("res://scenes/world/ability_pickup.tscn"),
	"shrine": preload("res://scenes/world/ability_shrine.tscn"),
	"bed": preload("res://scenes/world/cat_bed.tscn"),
	"sun": preload("res://scenes/world/healing_beam.tscn"),
	"npc": preload("res://scenes/world/npc.tscn"),
	"item": preload("res://scenes/world/quest_item.tscn"),
	"object": preload("res://scenes/world/world_object.tscn"),
	"door": preload("res://scenes/world/quest_door.tscn"),
	"spot": preload("res://scenes/world/quest_spot.tscn"),
	"breakable": preload("res://scenes/world/breakable.tscn"),
	"lesson": preload("res://scenes/world/lesson.tscn"),
	"ambush": preload("res://scenes/world/ambush.tscn"),
	"E": preload("res://scenes/enemies/bestiary_enemy.tscn"),
	"C": preload("res://scenes/world/pulley_crate.tscn"),
	"W": preload("res://scenes/world/cobweb.tscn"),
	"~": preload("res://scenes/world/water.tscn"),
	"F": preload("res://scenes/world/floating_platform.tscn"),
	"G": preload("res://scenes/world/sluice_gate.tscn"),
	"V": preload("res://scenes/world/valve.tscn"),
	"U": preload("res://scenes/world/updraft.tscn"),
	"H": preload("res://scenes/world/hoist_pair.tscn"),
	"B": preload("res://scenes/world/hay_bale.tscn"),
	"X": preload("res://scenes/world/crumble_tile.tscn"),
	"M": preload("res://scenes/world/bouncer.tscn"),
	"Y": preload("res://scenes/world/fountain_jet.tscn"),
	"Z": preload("res://scenes/world/thorn_wall.tscn"),
	"O": preload("res://scenes/world/pressure_root.tscn"),
	"bees": preload("res://scenes/world/bee_hive.tscn"),
	"wind": preload("res://scenes/world/wind_zone.tscn"),
	"ladder": preload("res://scenes/world/ladder.tscn"),
}
## Decorations the cat can climb: each gets a Ladder over it.
const CLIMBABLE := ["Ladder"]
## Decorations drawn with additive blending, so they brighten what's behind
## them like real light (per zone, since names repeat across zones).
const LIGHT_DECOR := {"house": ["Sunbeam", "SunbeamShort", "SconceGlow"], "barn": ["Sunbeam"]}
## Decorations that get a flickering glow: [glow image, where its centre sits
## on the decoration's image, in art pixels from the image's bottom centre].
const FLICKER_GLOWS := {"Sconce": ["SconceGlow", Vector2(0.5, -7.5)]}
const FLICKER_SCRIPT := "res://scripts/world/flicker_glow.gd"
## How far above its slot a flying creature hovers.
const FLYER_HEIGHT := 56.0
const RAT_IDS := ["rat_grey", "rat_plague"]

## Where each zone's decorations are looked up (its own first, then all).
const DECOR_DIRS := {
	"house": ["res://assets/tilesets/house/Props/"],
	"alley": ["res://assets/tilesets/alley/Props/"],
	"basement": ["res://assets/tilesets/basement/Props/"],
	"sewer": ["res://assets/tilesets/sewer/Props/"],
	"barn": ["res://assets/tilesets/barn/Props/"],
	"rooftop": ["res://assets/tilesets/rooftop/Props/"],
	"park": ["res://assets/tilesets/park/Props/"],
	"dark_forest": ["res://assets/tilesets/dark_forest/Props/"],
}
## Art for the generated zones (tools/art/<zone>_art.py), drawn by
## _paint_zone(). Every zone has Ground_<mask>_<variant> tiles for solid
## ground; the rest is per zone:
##   tileset       built by tools/build_zone_tileset.gd
##   platform      one-way platform tiles, <name>_Left/Middle/Right/Single
##   rail          tiles drawn in the open cell above a platform ("" for none)
##   soft          soft block art: [path with %d, number of variants]
##   pit_hazard    floor hazards in pit traps    } [path with %d,
##   floor_hazard  other floor hazards           }  number of variants]
##   wall_hazard   hazards on walls and ceilings }
##   hard_floor, hard_wall
##                 the same for "!" cells, in zones where the usual ones are
##                 prickly plants (left out: the same as the usual ones)
##   mechanics     folder with the zone's mechanics art: Crate_<w>x<h>, Rope,
##                 Pulley, Cobweb_<n>, WaterTop, Water, Gate, GateBottom,
##                 ValveGate, ValveDrain, Vent, Steam, Raft_<piece>,
##                 HayBale, StrappedBales, Hoist_<piece> (Rope and Pulley
##                 shared), Crumble, Leaf, Streak, Lily_<piece>, Mushroom,
##                 Trampoline, JetNozzle, JetWater, Spray, ThornWall,
##                 ThornWallTop, Root, RootPressed, Hive, Bee. Missing
##                 art (or "") makes them draw placeholders
const ZONE_ART := {
	"house": {
		"tileset": "res://resources/tilesets/house_tileset.tres",
		"platform": "Bookshelf",
		"rail": "",
		"soft": ["res://assets/tilesets/house/SoftBlocks/Boxes_%d.png", 3],
		"pit_hazard": ["res://assets/tilesets/house/Hazards/Bricks_%d.png", 2],
		"floor_hazard": ["res://assets/tilesets/house/Hazards/Bricks_%d.png", 2],
		"wall_hazard": ["res://assets/tilesets/house/Hazards/Cactus_%d.png", 2],
		"hard_wall": ["res://assets/tilesets/house/Hazards/Mirror_%d.png", 2],
		"mechanics": "",
		# Wallpaper behind each portal (an opening in the room's edge), by
		# the side it's on, and how many tiles in it reaches: see
		# _portal_papers.
		"portals": {"left": ["PortalSide", 2], "right": ["PortalSideRight", 2],
				"floor": ["PortalFloor", 2], "ceiling": ["PortalCeiling", 3]},
	},
	"alley": {
		"tileset": "res://resources/tilesets/alley_tileset.tres",
		"platform": "Grate",
		"rail": "Rail",
		"soft": ["res://assets/tilesets/alley/SoftBlocks/Boxes_%d.png", 3],
		"pit_hazard": ["res://assets/tilesets/alley/Hazards/Nails_%d.png", 2],
		"floor_hazard": ["res://assets/tilesets/alley/Hazards/Glass_%d.png", 2],
		"wall_hazard": ["res://assets/tilesets/alley/Hazards/Glass_%d.png", 2],
		"portals": {"left": ["PortalSide", 2], "right": ["PortalSideRight", 2], "floor": ["PortalFloor", 2]},
		"mechanics": "",
	},
	"basement": {
		"tileset": "res://resources/tilesets/basement_tileset.tres",
		"platform": "Shelf",
		"rail": "",
		"soft": ["res://assets/tilesets/basement/SoftBlocks/Boxes_%d.png", 3],
		"pit_hazard": ["res://assets/tilesets/basement/Hazards/Jars_%d.png", 2],
		"floor_hazard": ["res://assets/tilesets/basement/Hazards/Jars_%d.png", 2],
		"wall_hazard": ["res://assets/tilesets/basement/Hazards/Glass_%d.png", 2],
		"portals": {"left": ["PortalSide", 2], "right": ["PortalSideRight", 2], "ceiling": ["PortalCeiling", 3]},
		"mechanics": "res://assets/tilesets/basement/Mechanics/",
	},
	"sewer": {
		"tileset": "res://resources/tilesets/sewer_tileset.tres",
		"platform": "Pipe",
		"rail": "",
		"soft": ["res://assets/tilesets/sewer/SoftBlocks/Boxes_%d.png", 3],
		"pit_hazard": ["res://assets/tilesets/sewer/Hazards/Slime_%d.png", 2],
		"floor_hazard": ["res://assets/tilesets/sewer/Hazards/Slime_%d.png", 2],
		"wall_hazard": ["res://assets/tilesets/sewer/Hazards/SlimeDrip_%d.png", 2],
		"mechanics": "res://assets/tilesets/sewer/Mechanics/",
	},
	"barn": {
		"tileset": "res://resources/tilesets/barn_tileset.tres",
		"platform": "Beam",
		"rail": "",
		"soft": ["res://assets/tilesets/barn/SoftBlocks/Boxes_%d.png", 3],
		"pit_hazard": ["res://assets/tilesets/barn/Hazards/BarbedWire_%d.png", 2],
		"floor_hazard": ["res://assets/tilesets/barn/Hazards/BarbedWire_%d.png", 2],
		"wall_hazard": ["res://assets/tilesets/barn/Hazards/BarbedWire_%d.png", 2],
		"mechanics": "res://assets/tilesets/barn/Mechanics/",
	},
	"rooftop": {
		"tileset": "res://resources/tilesets/rooftop_tileset.tres",
		"platform": "Gutter",
		"rail": "",
		"soft": ["res://assets/tilesets/rooftop/SoftBlocks/Boxes_%d.png", 3],
		"pit_hazard": ["res://assets/tilesets/rooftop/Hazards/HotVent_%d.png", 2],
		"floor_hazard": ["res://assets/tilesets/rooftop/Hazards/HotVent_%d.png", 2],
		"wall_hazard": ["res://assets/tilesets/rooftop/Hazards/Wires_%d.png", 2],
		"mechanics": "res://assets/tilesets/rooftop/Mechanics/",
	},
	"park": {
		"tileset": "res://resources/tilesets/park_tileset.tres",
		"platform": "Branch",
		"rail": "",
		"soft": ["res://assets/tilesets/park/SoftBlocks/Leaves_%d.png", 3],
		"pit_hazard": ["res://assets/tilesets/park/Hazards/Nettles_%d.png", 2],
		"floor_hazard": ["res://assets/tilesets/park/Hazards/Nettles_%d.png", 2],
		"wall_hazard": ["res://assets/tilesets/park/Hazards/Brambles_%d.png", 2],
		"hard_floor": ["res://assets/tilesets/park/Hazards/Railings_%d.png", 2],
		"hard_wall": ["res://assets/tilesets/park/Hazards/Railings_%d.png", 2],
		"portals": {"left": ["PortalSide", 2], "right": ["PortalSideRight", 2]},
		"mechanics": "res://assets/tilesets/park/Mechanics/",
	},
	"dark_forest": {
		"tileset": "res://resources/tilesets/dark_forest_tileset.tres",
		"platform": "Ledge",
		"rail": "",
		"soft": ["res://assets/tilesets/dark_forest/SoftBlocks/Log_%d.png", 3],
		"pit_hazard": ["res://assets/tilesets/dark_forest/Hazards/Sap_%d.png", 2],
		"floor_hazard": ["res://assets/tilesets/dark_forest/Hazards/Sap_%d.png", 2],
		"wall_hazard": ["res://assets/tilesets/dark_forest/Hazards/Brambles_%d.png", 2],
		"hard_wall": ["res://assets/tilesets/dark_forest/Hazards/Crystals_%d.png", 2],
		"mechanics": "res://assets/tilesets/dark_forest/Mechanics/",
	},
}
## Cobweb art variants in a zone's mechanics folder.
const COBWEB_VARIANTS := 3
## Room left at the top of a pulley crate's shaft for the pulley.
const PULLEY_ROOM := 16.0
## Parallax layers per zone: [image, scroll scale, z index]. Scale 0 stays
## fixed on screen; small values drift slowly, so they look far away.
const BACKGROUNDS := {
	"house": [
		["res://assets/backgrounds/house/Sky.png", 0.0, -10],
		["res://assets/backgrounds/house/Far.png", 0.15, -9],
		["res://assets/backgrounds/house/Mid.png", 0.35, -8],
	],
	"alley": [
		["res://assets/backgrounds/alley/Sky.png", 0.0, -10],
		["res://assets/backgrounds/alley/Far.png", 0.15, -9],
		["res://assets/backgrounds/alley/Mid.png", 0.35, -8],
	],
	"basement": [
		["res://assets/backgrounds/basement/Back.png", 0.0, -10],
		["res://assets/backgrounds/basement/Far.png", 0.15, -9],
		["res://assets/backgrounds/basement/Mid.png", 0.35, -8],
	],
	"sewer": [
		["res://assets/backgrounds/sewer/Back.png", 0.0, -10],
		["res://assets/backgrounds/sewer/Far.png", 0.15, -9],
		["res://assets/backgrounds/sewer/Mid.png", 0.35, -8],
	],
	"barn": [
		["res://assets/backgrounds/barn/Sky.png", 0.0, -10],
		["res://assets/backgrounds/barn/Far.png", 0.15, -9],
		["res://assets/backgrounds/barn/Mid.png", 0.35, -8],
	],
	"rooftop": [
		["res://assets/backgrounds/rooftop/Sky.png", 0.0, -10],
		["res://assets/backgrounds/rooftop/Far.png", 0.15, -9],
		["res://assets/backgrounds/rooftop/Mid.png", 0.35, -8],
	],
	"park": [
		["res://assets/backgrounds/park/Sky.png", 0.0, -10],
		["res://assets/backgrounds/park/Far.png", 0.15, -9],
		["res://assets/backgrounds/park/Mid.png", 0.35, -8],
	],
	"dark_forest": [
		["res://assets/backgrounds/dark_forest/Sky.png", 0.0, -10],
		["res://assets/backgrounds/dark_forest/Far.png", 0.15, -9],
		["res://assets/backgrounds/dark_forest/Mid.png", 0.35, -8],
	],
}
const VIEW := Vector2(640, 360)
## Zone art is drawn at half size and shown at this scale, so it's in
## proportion with the cat.
const HOUSE_SCALE := 2.0
const HASH := 35  # "#"
const DASH := 45  # "-"
const CARET := 94  # "^"
const BANG := 33  # "!"
const CRACKED := 75  # "K"
const SLASH := 47  # "/"
const BACKSLASH := 92  # "\\"


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("Usage: godot --headless res://tools/bake_room.tscn -- <room_name>")
		get_tree().quit(1)
		return
	var room_name: String = args[0]
	var tileset := _get_or_build_tileset()
	var err := _bake(room_name, tileset)
	get_tree().quit(0 if err == OK else 1)


func _bake(room_name: String, tileset: TileSet) -> Error:
	var map_text := FileAccess.get_file_as_string("res://tools/rooms/%s.txt" % room_name)
	if map_text.is_empty():
		push_error("Map not found: tools/rooms/%s.txt" % room_name)
		return ERR_FILE_NOT_FOUND
	var lines := map_text.split("\n", false)

	var root := Node2D.new()
	root.name = room_name.to_pascal_case()
	root.set_script(load("res://scripts/world/room.gd"))
	root.set("room_id", room_name)
	var width := 0
	for line in lines:
		width = maxi(width, line.length())
	root.set("size_tiles", Vector2i(width, lines.size()))
	var hint_path := "res://tools/rooms/%s.hint.txt" % room_name
	if FileAccess.file_exists(hint_path):
		root.set("hud_hint", FileAccess.get_file_as_string(hint_path).strip_edges())

	var terrain := TileMapLayer.new()
	terrain.name = "Terrain"
	terrain.tile_set = tileset
	_add(root, root, terrain)
	var spawns := Node2D.new()
	spawns.name = "Spawns"
	_add(root, root, spawns)
	var entities := Node2D.new()
	entities.name = "Entities"
	_add(root, root, entities)

	var creature_slots: Array[Vector2i] = []
	var crate_cells: Array[Vector2i] = []
	var water_cells: Array[Vector2i] = []
	var raft_cells: Array[Vector2i] = []
	var gate_cells: Array[Vector2i] = []
	var valves: Array = []  # [cell, kind]
	var hoist_cells: Array[Vector2i] = []
	var bale_cells: Array[Vector2i] = []
	var stack_cells: Array[Vector2i] = []
	var lily_cells: Array[Vector2i] = []
	var thorn_cells: Array[Vector2i] = []
	var cracked_cells: Array[Vector2i] = []
	var root_cells: Array[Vector2i] = []
	var bouncer_cells := {"M": [] as Array[Vector2i], "J": [] as Array[Vector2i]}
	var rats_placed := 0
	var map_grid := Grid.new(lines)
	for y in lines.size():
		var line := lines[y]
		for x in line.length():
			var c := line[x]
			var cell := Vector2i(x, y)
			var center := Vector2(x * TILE + TILE / 2.0, y * TILE + TILE / 2.0)
			var feet := Vector2(x * TILE + TILE / 2.0, (y + 1) * TILE)
			match c:
				"#":
					terrain.set_cell(cell, 0, SOLID)
				"-":
					terrain.set_cell(cell, 0, ONE_WAY)
				"/":
					terrain.set_cell(cell, 0, SLOPE_UP)
				"\\":
					terrain.set_cell(cell, 0, SLOPE_DOWN)
				"X":
					_spawn(root, entities, _scenes[c], center)
				"S":
					_spawn(root, entities, _scenes[c], center)
				"^", "!":
					var hazard := _spawn(root, entities, _scenes[c], center)
					hazard.rotation = _hazard_rotation(lines, x, y)
					# Pit hazards hurt enemies knocked into the pit too.
					if is_zero_approx(hazard.rotation) and _in_pit(map_grid, cell):
						hazard.set("hurts_enemies", true)
				"K":
					cracked_cells.append(cell)
				"R":
					var rat := _spawn(root, entities, _scenes["E"], feet)
					rat.name = "Rat%d" % (rats_placed + 1)
					rat.set("creature_id", RAT_IDS[rats_placed % RAT_IDS.size()])
					rats_placed += 1
				"P":
					var marker := Marker2D.new()
					marker.name = "Default"
					marker.position = feet
					_add(root, spawns, marker)
				"1", "2", "3", "4", "5", "6", "7":
					var pickup := _spawn(root, entities, _scenes["pickup"], feet)
					pickup.set("ability", ABILITIES[int(c) - 1])
				"E":
					creature_slots.append(cell)
				"A", "Q":
					var arena := root.get_node_or_null(^"MobArena")
					if arena == null:
						arena = Node2D.new()
						arena.name = "MobArena"
						arena.set_script(load("res://scripts/world/mob_arena.gd"))
						_add(root, root, arena)
					var point := Marker2D.new()
					var prefix := "Spawn" if c == "A" else "PlatformSpawn"
					point.name = "%s%d" % [prefix, arena.get_children().filter(
							func(n: Node) -> bool: return String(n.name).begins_with(prefix)).size() + 1]
					point.position = feet
					_add(root, arena, point)
				"C":
					crate_cells.append(cell)
				"W":
					_spawn(root, entities, _scenes[c], center)
				"~":
					water_cells.append(cell)
				"F":
					water_cells.append(cell)
					raft_cells.append(cell)
				"G":
					gate_cells.append(cell)
				"V":
					valves.append([cell, Valve.Kind.GATE])
				"D":
					valves.append([cell, Valve.Kind.DRAIN])
				"H":
					hoist_cells.append(cell)
				"B":
					bale_cells.append(cell)
				"T":
					stack_cells.append(cell)
				"L":
					water_cells.append(cell)
					lily_cells.append(cell)
				"Z":
					thorn_cells.append(cell)
				"O":
					root_cells.append(cell)
				"M", "J":
					(bouncer_cells[c] as Array[Vector2i]).append(cell)
				"Y":
					var jet := _spawn(root, entities, _scenes[c], feet)
					jet.set("height_cells", mini(8, _open_cells_up(lines, x, y)))
				"U":
					var vent := _spawn(root, entities, _scenes[c], feet)
					vent.set("height_cells", _open_cells_up(lines, x, y))
				" ":
					pass
				_:
					push_warning("Unknown map character '%s' at %s" % [c, cell])

	_place_portal_spawns(room_name, spawns, lines)
	_place_creatures(root, entities, creature_slots)
	_place_crates(root, entities, lines, crate_cells)
	var pools := _place_water(root, entities, water_cells, raft_cells, lily_cells)
	_place_bouncers(root, entities, bouncer_cells)
	_place_thorn_walls(root, entities, thorn_cells, root_cells)
	_place_cracked(root, entities, cracked_cells)
	var gates := _place_gates(root, entities, gate_cells)
	_place_valves(root, entities, valves, gates, pools)
	_place_hoists(root, entities, lines, hoist_cells)
	_place_bales(root, entities, bale_cells, Vector2i(2, 2))
	_place_bales(root, entities, stack_cells, Vector2i(2, 4))
	_apply_decor(room_name, root, terrain, lines)
	var too_near := false
	for v: Array in SpawnRules.violations(root):
		if SpawnRules.is_haven(v[1]):
			too_near = true
			push_error("%s: %s is %d px from %s; at least %d, clear of its attacks (SpawnRules)" % [room_name, v[0], v[2], v[1], v[3]])
			continue
		push_warning("%s: %s is %d px from spawn point %s; at least %d (SpawnRules)" % [room_name, v[0], v[2], v[1], v[3]])

	if too_near:
		root.free()
		return ERR_INVALID_DATA

	# Test rooms are exempt from the 3x4 screen limit on game rooms.
	var size := Vector2(terrain.get_used_rect().size * TILE)
	if not room_name.begins_with("test") and (size.x > 1920 or size.y > 1440):
		push_warning("Room is %s px, larger than the 3x4 screen limit (1920x1440)" % size)

	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err == OK:
		var out := "res://scenes/rooms/%s.tscn" % room_name
		DirAccess.make_dir_recursive_absolute("res://scenes/rooms")
		err = ResourceSaver.save(packed, out)
		print("Baked ", out, " (", lines.size(), " rows): ", error_string(err))
	root.free()
	return err


# --- Art -----------------------------------------------------------------------

func _apply_decor(room_name: String, root: Node2D, terrain: TileMapLayer, lines: PackedStringArray) -> void:
	var path := "res://tools/rooms/%s.decor.txt" % room_name
	if not FileAccess.file_exists(path):
		return
	var wallpapers: Array = []  # [name, Rect2i] in file order
	var grounds: Array = []  # [tile prefix, Rect2i] in file order
	var platforms: Array = []  # [tile prefix, Rect2i] in file order
	var decorations: Array = []  # [asset, cell, offset]
	var suns: Array[Vector2i] = []
	var hazard_art: Array = []  # [zone, art name, Rect2i]
	var style := ""
	var background := ""
	for raw in FileAccess.get_file_as_string(path).split("\n"):
		var line := raw.get_slice("#", 0).strip_edges()
		if line.is_empty():
			continue
		var parts := line.split(" ", false)
		match parts[0]:
			"tileset":
				style = parts[1]
			"background":
				background = parts[1]
			"wallpaper":
				var r := Rect2i(int(parts[2]), int(parts[3]), 0, 0)
				r.end = Vector2i(int(parts[4]) + 1, int(parts[5]) + 1)
				wallpapers.append([parts[1], r])
			"ground", "platform":
				var area := Rect2i(int(parts[2]), int(parts[3]), 0, 0)
				area.end = Vector2i(int(parts[4]) + 1, int(parts[5]) + 1)
				(grounds if parts[0] == "ground" else platforms).append([parts[1], area])
			"wind":
				_place_wind(root, parts)
			"bees":
				_place_hive(root, parts)
			"path":
				_place_path(root, parts)
			"enemy":
				_place_enemy(root, parts)
			"spawn":
				var marker := root.get_node_or_null(NodePath("Spawns/Portal" + parts[1])) as Marker2D
				if marker == null:
					push_error("spawn: no portal %s in %s" % [parts[1], room_name])
				else:
					marker.position = Vector2(int(parts[2]) * TILE + TILE / 2.0, (int(parts[3]) + 1) * TILE)
			"hazard":
				hazard_art.append([parts[1], parts[2], Rect2i(int(parts[3]), int(parts[4]), 0, 0)])
				(hazard_art[-1] as Array)[2].end = Vector2i(int(parts[5]) + 1, int(parts[6]) + 1)
			"shrine":
				var shrine := _spawn(root, root.get_node("Entities"), _scenes["shrine"],
						Vector2(int(parts[2]) * TILE + TILE / 2.0, (int(parts[3]) + 1) * TILE))
				shrine.name = "%sShrine" % parts[1].to_pascal_case()
				shrine.set("ability", parts[1])
			"npc", "item", "object", "door", "spot", "breakable", "lesson":
				_place_quest_thing(root, parts)
			"ambush", "shut", "wave":
				_place_ambush(root, parts)
			"sun":
				suns.append(Vector2i(int(parts[1]), int(parts[2])))
			"bed":
				var spot := Vector2(int(parts[1]) * TILE + TILE / 2.0, (int(parts[2]) + 1) * TILE)
				if root.has_node(^"Entities/CatBed"):
					push_error("bed: %s has more than one" % room_name)
				_spawn(root, root.get_node("Entities"), _scenes["bed"], spot).name = "CatBed"
				# Where a saved game starts, and Hard brings the cat back to: a
				# spawn point like the portals' (SpawnRules keeps enemies off it).
				var marker := Marker2D.new()
				marker.name = "Bed"
				marker.position = spot
				_add(root, root.get_node("Spawns"), marker)
			_:
				var offset := Vector2.ZERO
				if parts.size() >= 5:
					offset = Vector2(float(parts[3]), float(parts[4]))
				decorations.append([parts[0], Vector2i(int(parts[1]), int(parts[2])), offset])

	for i in suns.size():
		_place_sun(root, style, lines, suns[i], i + 1)
	if ZONE_ART.has(style):
		_paint_zone(style, root, terrain, lines, wallpapers, grounds, platforms)
	for h: Array in hazard_art:
		for node in root.get_node("Entities").get_children():
			var cell := Vector2i((node.position / TILE).floor())
			if node is Spikes and (h[2] as Rect2i).has_point(cell):
				_dress_hazard(node, ["res://assets/tilesets/%s/Hazards/%s" % [h[0], h[1]] + "_%d.png", 2], _cell_hash(cell))
	if not background.is_empty():
		_add_background(root, terrain, background)
	var decor := Node2D.new()
	decor.name = "Decor"
	decor.z_index = -1
	_add(root, root, decor)
	root.move_child(decor, terrain.get_index() + 1)
	for d: Array in decorations:
		_place_decoration(root, decor, d[0], d[1], d[2], style)


## The map characters as a flat byte grid (reading the strings directly is slow).
class Grid:
	var w := 0
	var h := 0
	var bytes := PackedByteArray()

	func _init(lines: PackedStringArray) -> void:
		for line in lines:
			w = maxi(w, line.length())
		h = lines.size()
		bytes.resize(w * h)
		for y in h:
			var row := lines[y].to_ascii_buffer()
			for x in row.size():
				bytes[y * w + x] = row[x]

	func is_char(x: int, y: int, c: int) -> bool:
		return x >= 0 and y >= 0 and x < w and y < h and bytes[y * w + x] == c

	## Solid ground; cells off the map count as solid so room edges get no kerb.
	func solid(x: int, y: int) -> bool:
		return x < 0 or y < 0 or x >= w or y >= h or bytes[y * w + x] == HASH

	## 1 for a slope rising to the right ("/"), -1 for "\", else 0.
	func slope(x: int, y: int) -> int:
		if is_char(x, y, SLASH):
			return 1
		if is_char(x, y, BACKSLASH):
			return -1
		return 0

	## A wall that moves out of the way (thorn wall Z, sluice gate G, pulley
	## crate C) or breaks (cracked floor K): what's behind it shows then.
	func moving_wall(x: int, y: int) -> bool:
		return is_char(x, y, 90) or is_char(x, y, 71) or is_char(x, y, 67) or is_char(x, y, CRACKED)

	func hazard(x: int, y: int) -> bool:
		return is_char(x, y, CARET) or is_char(x, y, BANG)

	## A hazard cell, or an open cell with a hazard below it in the same
	## column, with only open cells between (the gap in the floor above a pit
	## trap, however deep).
	func pit_cell(x: int, y: int) -> bool:
		if hazard(x, y):
			return true
		var yy := y
		while yy < h and not solid(x, yy):
			if hazard(x, yy):
				return true
			yy += 1
		return false

	## Whether the side of solid cell (x, y) facing `dir` is hidden by its
	## neighbour: solid ground, or a slope whose full edge meets it.
	func covered(x: int, y: int, dir: Vector2i) -> bool:
		var nx := x + dir.x
		var ny := y + dir.y
		if solid(nx, ny):
			return true
		var s := slope(nx, ny)
		if s == 0:
			return false
		if dir == Vector2i.UP:
			return true  # A slope's bottom edge is full.
		if dir == Vector2i.RIGHT:
			return s == -1  # "\" has a full left edge.
		if dir == Vector2i.LEFT:
			return s == 1  # "/" has a full right edge.
		return false


## The portal wallpaper tiles for a zone that has them (ZONE_ART "portals":
## for each side, the paper and how many tiles in it reaches): {cell: tile
## name}. Behind each opening in the room's outer edge (a run of open cells
## along the border, as tools/world.py finds them: corners never count,
## solid ground and soft blocks close it): an opening in the left or right
## side gets that side's paper (shaded from the opening, so the left and
## right ones mirror), one in the floor the floor paper, one in the ceiling
## the ceiling paper; tile 0 at the opening, the darkest.
## Side ones ("left", "right") are shadow only, laid over the room's own
## wallpaper there (in the PortalShade layer); floor and ceiling ones are
## pictures of their own, in place of the wallpaper. Returns {cell: [tile,
## whether it's a shade]}.
static func _portal_papers(grid: Grid, papers: Dictionary) -> Dictionary:
	var out := {}
	if papers.is_empty():
		return out
	var soft := "S".unicode_at(0)
	var closed := func(x: int, y: int) -> bool:
		var c := grid.bytes[y * grid.w + x]
		return c == HASH or c == soft or c == CRACKED
	for x in range(1, grid.w - 1):
		if papers.has("ceiling") and not closed.call(x, 0):
			for d in int(papers.ceiling[1]):
				out[Vector2i(x, d)] = ["%s_Tile%d" % [papers.ceiling[0], d], false]
		if papers.has("floor") and not closed.call(x, grid.h - 1):
			for d in int(papers.floor[1]):
				out[Vector2i(x, grid.h - 1 - d)] = ["%s_Tile%d" % [papers.floor[0], d], false]
	for y in range(1, grid.h - 1):
		if not closed.call(0, y):
			for d in int(papers.left[1]):
				out[Vector2i(d, y)] = ["%s_Tile%d" % [papers.left[0], d], true]
		if not closed.call(grid.w - 1, y):
			for d in int(papers.right[1]):
				out[Vector2i(grid.w - 1 - d, y)] = ["%s_Tile%d" % [papers.right[0], d], true]
	return out


## The wallpaper covering a cell (later decor lines win), or "" for none
## (including a "wallpaper none" hole, e.g. for a window to look through).
static func _wallpaper_at(wallpapers: Array, cell: Vector2i) -> String:
	var paper := _material_at(wallpapers, cell, "")
	return "" if paper == "none" else paper


## The material named for a cell by "ground", "platform" or "wallpaper" decor
## lines (later lines win), or `fallback` if none covers it.
static func _material_at(areas: Array, cell: Vector2i, fallback: String) -> String:
	for i in range(areas.size() - 1, -1, -1):
		if (areas[i][1] as Rect2i).has_point(cell):
			return areas[i][0]
	return fallback


## The wallpaper for a cell down in a pit (or behind any hazard): the first
## wallpaper straight up its column, past the rest of the pit, so a pit dug
## into a papered room doesn't show the parallax through the floor. None if
## the column above opens onto bare background (or a "none" hole) first.
static func _pit_wallpaper(wallpapers: Array, grid: Grid, cell: Vector2i) -> String:
	for d in range(1, 7):
		var above := cell - Vector2i(0, d)
		var paper := _material_at(wallpapers, above, "")
		if paper == "none":
			return ""
		if not paper.is_empty():
			return paper
		if not grid.pit_cell(above.x, above.y):
			return ""
	return ""


## The wallpaper nearest a cell: along its row first (left, then right), then
## its column. Used behind moving walls the decor file left bare, so opening
## one doesn't leave a hole through to the parallax background.
static func _nearest_wallpaper(wallpapers: Array, cell: Vector2i) -> String:
	for dirs: Array in [[Vector2i.LEFT, Vector2i.RIGHT], [Vector2i.UP, Vector2i.DOWN]]:
		for d in range(1, 9):
			for dir: Vector2i in dirs:
				var paper := _wallpaper_at(wallpapers, cell + dir * d)
				if not paper.is_empty():
					return paper
	return ""


## Draws the room with a generated zone's tiles (tools/art/<zone>_art.py,
## see ZONE_ART), at 2x. Behind its portals, zones with portal wallpaper
## (the house, alley, basement and park, for now) get it (_portal_papers: side ones a shadow over the
## room's own wallpaper, so they suit any). Solid ground is picked by which sides
## are open (a top surface, dark edges on the sides and underneath) with a
## few random variants (Ground_ tiles, or another finish where "ground" decor
## lines ask); one-way platforms get the zone's platform tiles (or others
## where "platform" lines ask), and a
## railing in the cell above if the zone has one. Wallpaper is only drawn
## where the decor file asks for it, so the rest of the room shows the
## parallax background, and behind moving walls (thorn walls, sluice gates,
## pulley crates), which get the nearest wallpaper if the decor file left
## them bare, and down in pits, which get the wallpaper above them. Soft blocks, hazards, cobwebs and pulley crates get
## the zone's art too.
func _paint_zone(zone: String, root: Node2D, terrain: TileMapLayer, lines: PackedStringArray, wallpapers: Array,
		grounds: Array = [], platforms: Array = []) -> void:
	var art: Dictionary = ZONE_ART[zone]
	var ts: TileSet = load(art["tileset"])
	var ids := tile_ids(ts)
	terrain.visible = false  # Collision only from here on.
	var wallpaper := _art_layer(root, terrain, "Wallpaper", ts, -3, Color.WHITE, 0)
	# Side portals' shadow, over the wallpaper.
	var shade: TileMapLayer = null
	if art.has("portals"):
		shade = _art_layer(root, terrain, "PortalShade", ts, -3, Color.WHITE, 1)
	var rails := _art_layer(root, terrain, "Rails", ts, -1, Color.WHITE, 1)
	var structure := _art_layer(root, terrain, "Structure", ts, 0, Color.WHITE, 2)
	var platform: String = art["platform"]
	var rail: String = art["rail"]
	var grid := Grid.new(lines)
	var portal_papers := _portal_papers(grid, art.get("portals", {}))
	for y in grid.h:
		for x in grid.w:
			var cell := Vector2i(x, y)
			var variant := _cell_hash(cell)
			var portal: Array = portal_papers.get(cell, [])
			if not portal.is_empty() and not portal[1]:
				_set_tile(wallpaper, ids, cell, portal[0])
			else:
				if not portal.is_empty():
					_set_tile(shade, ids, cell, portal[0])
				var paper := _wallpaper_at(wallpapers, cell)
				if paper.is_empty() and not portal.is_empty():
					paper = _nearest_wallpaper(wallpapers, cell)  # the room's edge, under the shade
				if paper.is_empty() and grid.moving_wall(x, y):
					paper = _nearest_wallpaper(wallpapers, cell)
				elif paper.is_empty() and grid.pit_cell(x, y):
					paper = _pit_wallpaper(wallpapers, grid, cell)
				if not paper.is_empty():
					_set_tile(wallpaper, ids, cell, "%s_Tile%d" % [paper, variant % 3])
			var slope := grid.slope(x, y)
			if slope != 0:
				_set_tile(structure, ids, cell, "SlopeUp" if slope > 0 else "SlopeDown")
			elif grid.solid(x, y):
				var mask := 0
				if not grid.covered(x, y, Vector2i.UP): mask |= 1
				if not grid.covered(x, y, Vector2i.RIGHT): mask |= 2
				if not grid.covered(x, y, Vector2i.DOWN): mask |= 4
				if not grid.covered(x, y, Vector2i.LEFT): mask |= 8
				# Crack variant (3) only now and then.
				var v := variant % 3 if variant % 13 != 0 else 3
				var ground := _material_at(grounds, cell, "Ground")
				_set_tile(structure, ids, cell, "%s_%02d_%d" % [ground, mask, v])
			elif grid.is_char(x, y, DASH):
				var piece := _platform_piece(grid.is_char(x - 1, y, DASH), grid.is_char(x + 1, y, DASH))
				_set_tile(structure, ids, cell, _material_at(platforms, cell, platform) + "_" + piece)
				if not rail.is_empty() and not grid.solid(x, y - 1) and not grid.is_char(x, y - 1, DASH):
					_set_tile(rails, ids, cell + Vector2i.UP, rail + "_" + piece)

	# Floor hazards in pit traps can have their own art (the alley's rusty
	# nails); other floor hazards, and those on walls and ceilings, theirs.
	var mechanics: String = art["mechanics"]
	for node in root.get_node("Entities").get_children():
		var cell := Vector2i((node.position / TILE).floor())
		var pick := _cell_hash(cell)
		if node is SoftBlock:
			node.texture = _variant_texture(art["soft"], pick)
		elif node is Spikes:
			var key := "wall_hazard"
			if is_zero_approx(node.rotation):
				key = "pit_hazard" if _in_pit(grid, cell) else "floor_hazard"
			if grid.is_char(cell.x, cell.y, BANG):
				key = "hard_wall" if key == "wall_hazard" else "hard_floor"
				if not art.has(key):
					key = "wall_hazard" if key == "hard_wall" else "floor_hazard"
			_dress_hazard(node, art[key], pick)
		elif node is CrackedFloor:
			node.tile_set = ts
			var tiles: Array[Vector2i] = []
			var size: Vector2i = node.size_cells
			for y in size.y:
				for x in size.x:
					var c := cell + Vector2i(x, y)
					# The same tile solid ground would get there, but with no
					# edge toward the ground it's set in.
					var mask := 0
					if y == 0 and not grid.solid(c.x, c.y - 1): mask |= 1
					if y == size.y - 1 and not grid.solid(c.x, c.y + 1): mask |= 4
					var tile_name := "%s_%02d_%d" % [_material_at(grounds, c, "Ground"), mask, _cell_hash(c) % 3]
					tiles.append(ids[tile_name][1])
			node.tiles = tiles
		elif node is Cobweb and not mechanics.is_empty():
			node.texture = _variant_texture([mechanics + "Cobweb_%d.png", COBWEB_VARIANTS], pick)
		elif node is PulleyCrate and not mechanics.is_empty():
			var size: Vector2i = node.size_cells
			var crate_path := mechanics + "Crate_%dx%d.png" % [size.x, size.y]
			if ResourceLoader.exists(crate_path):
				node.crate_texture = load(crate_path)
			else:
				push_warning("No crate art for a %dx%d crate: %s" % [size.x, size.y, crate_path])
			node.rope_texture = load(mechanics + "Rope.png")
			node.pulley_texture = load(mechanics + "Pulley.png")
		elif node is Water and not mechanics.is_empty():
			node.surface_texture = _mechanic_texture(mechanics, "WaterTop")
			node.fill_texture = _mechanic_texture(mechanics, "Water")
		elif node is SluiceGate and not mechanics.is_empty():
			node.gate_texture = _mechanic_texture(mechanics, "Gate")
			node.bottom_texture = _mechanic_texture(mechanics, "GateBottom")
		elif node is Valve and not mechanics.is_empty():
			node.texture = _mechanic_texture(mechanics, "ValveDrain" if node.kind == Valve.Kind.DRAIN else "ValveGate")
		elif node is Updraft and not mechanics.is_empty():
			node.vent_texture = _mechanic_texture(mechanics, "Vent")
			node.steam_texture = _mechanic_texture(mechanics, "Steam")
		elif node is FloatingPlatform and not mechanics.is_empty():
			var pieces: Array[Texture2D] = []
			for piece in ["Left", "Middle", "Right", "Single"]:
				var tex := _mechanic_texture(mechanics, ("Lily_" if node.sinks else "Raft_") + piece)
				if tex:
					pieces.append(tex)
			node.textures = pieces
			if node.sinks:
				node.stem_texture = _mechanic_texture(mechanics, "LilyStem")
		elif node is HoistPair and not mechanics.is_empty():
			var hoist_art: Array[Texture2D] = []
			for piece in ["Left", "Middle", "Right", "Single"]:
				var tex := _mechanic_texture(mechanics, "Hoist_" + piece)
				if tex:
					hoist_art.append(tex)
			node.platform_textures = hoist_art
			node.rope_texture = _mechanic_texture(mechanics, "Rope")
			node.pulley_texture = _mechanic_texture(mechanics, "Pulley")
		elif node is ThornWall and not mechanics.is_empty():
			node.wall_texture = _mechanic_texture(mechanics, "ThornWall")
			node.top_texture = _mechanic_texture(mechanics, "ThornWallTop")
		elif node is PressureRoot and not mechanics.is_empty():
			node.texture = _mechanic_texture(mechanics, "Root")
			node.pressed_texture = _mechanic_texture(mechanics, "RootPressed")
		elif node is BeeHive and not mechanics.is_empty():
			node.hive_texture = _mechanic_texture(mechanics, "Hive")
			node.bee_texture = _mechanic_texture(mechanics, "Bee")
		elif node is Bouncer and not mechanics.is_empty():
			node.texture = _mechanic_texture(mechanics, "Trampoline" if node.kind == Bouncer.Kind.TRAMPOLINE else "Mushroom")
		elif node is FountainJet and not mechanics.is_empty():
			node.nozzle_texture = _mechanic_texture(mechanics, "JetNozzle")
			node.water_texture = _mechanic_texture(mechanics, "JetWater")
			node.spray_texture = _mechanic_texture(mechanics, "Spray")
		elif node is CrumbleTile and not mechanics.is_empty():
			node.texture = _mechanic_texture(mechanics, "Crumble")
		elif node is WindZone and not mechanics.is_empty():
			node.leaf_texture = _mechanic_texture(mechanics, "Leaf")
			node.streak_texture = _mechanic_texture(mechanics, "Streak")
		elif node is HayBale and not mechanics.is_empty():
			node.texture = _mechanic_texture(mechanics, "StrappedBales" if node.weight > 1 else "HayBale")


## Gives a hazard its art, and with it what kind it is ("Brambles_1.png" is
## Brambles: Spikes.kind).
static func _dress_hazard(node: Node, spec: Array, pick: int) -> void:
	node.texture = _variant_texture(spec, pick)
	node.kind = (spec[0] as String).get_file().get_slice("_", 0)


## A zone's mechanics art by name, or null (the mechanic then draws a placeholder).
static func _mechanic_texture(folder: String, art: String) -> Texture2D:
	var path := folder + art + ".png"
	return load(path) if ResourceLoader.exists(path) else null


## One of a zone's numbered art variants ([path with %d, count]), picked by n.
static func _variant_texture(spec: Array, n: int) -> Texture2D:
	return load((spec[0] as String) % (n % int(spec[1]) + 1))


## Hazards are built pointing up; turn one to point away from the solid
## ground next to it: a floor below wins, then a ceiling, then a wall.
static func _hazard_rotation(lines: PackedStringArray, x: int, y: int) -> float:
	var solid := func(cx: int, cy: int) -> bool:
		return cy >= 0 and cy < lines.size() and cx >= 0 and cx < lines[cy].length() and lines[cy][cx] == "#"
	if solid.call(x, y + 1):
		return 0.0
	if solid.call(x, y - 1):
		return PI
	if solid.call(x - 1, y):
		return PI / 2.0  # on a wall to its left: points right
	if solid.call(x + 1, y):
		return -PI / 2.0  # on a wall to its right: points left
	return 0.0


## A floor hazard is in a pit trap when the run of floor hazards it belongs
## to (along its row) is boxed in by solid ground at both ends, level with it.
## A run on flat ground, or at the edge of a drop, isn't a pit.
static func _in_pit(grid: Grid, cell: Vector2i) -> bool:
	var ends: Array[bool] = []
	for dir: int in [-1, 1]:
		var x := cell.x
		while grid.hazard(x + dir, cell.y) and grid.solid(x + dir, cell.y + 1):
			x += dir
		ends.append(grid.solid(x + dir, cell.y))
	return ends[0] and ends[1]


static func _platform_piece(left: bool, right: bool) -> String:
	if not left and not right:
		return "Single"
	if not left:
		return "Left"
	if not right:
		return "Right"
	return "Middle"


## A stable pseudo-random number per cell, so re-baking gives the same art.
static func _cell_hash(cell: Vector2i) -> int:
	var n := cell.x * 73856093 ^ cell.y * 19349663
	return absi(n) % 9973


## Parallax layers that follow the camera at a fraction of its speed. Each is
## placed so its bottom edge stays below the screen wherever the camera is in
## this room, and repeats sideways.
func _add_background(root: Node2D, terrain: TileMapLayer, zone: String) -> void:
	if not BACKGROUNDS.has(zone):
		push_warning("No background called " + zone)
		return
	var room := Rect2(Vector2(terrain.get_used_rect().position * TILE), Vector2(terrain.get_used_rect().size * TILE))
	var camera_max := (room.end - VIEW).max(room.position)
	for layer: Array in BACKGROUNDS[zone]:
		var tex: Texture2D = load(layer[0])
		var scroll: float = layer[1]
		var size := tex.get_size() * HOUSE_SCALE
		var parallax := Parallax2D.new()
		parallax.name = (layer[0] as String).get_file().get_basename() + "Layer"
		parallax.scroll_scale = Vector2(scroll, scroll)
		parallax.repeat_size = Vector2(size.x, 0)
		parallax.repeat_times = 3
		parallax.z_index = layer[2]
		var sprite := Sprite2D.new()
		sprite.name = "Image"
		sprite.texture = tex
		sprite.centered = false
		sprite.scale = Vector2(HOUSE_SCALE, HOUSE_SCALE)
		# On screen the layer sits at (position - scroll * camera); keep its
		# bottom at the screen's bottom edge when the camera is lowest.
		sprite.position = Vector2(0, VIEW.y - size.y + scroll * camera_max.y)
		_add(root, root, parallax)
		root.move_child(parallax, 0)
		_add(root, parallax, sprite)


func _art_layer(root: Node2D, terrain: TileMapLayer, layer_name: String, ts: TileSet, z: int, tint: Color, order := -1) -> TileMapLayer:
	var layer := TileMapLayer.new()
	layer.name = layer_name
	layer.tile_set = ts
	layer.z_index = z
	layer.modulate = tint
	layer.collision_enabled = false
	layer.scale = Vector2(HOUSE_SCALE, HOUSE_SCALE)
	_add(root, root, layer)
	if order < 0:
		order = ["Wallpaper", "Backing", "Structure"].find(layer_name)
	root.move_child(layer, terrain.get_index() + 1 + order)
	return layer


## Every tile in a tileset by name: name -> [source id, atlas coords].
## Zone tilesets (tools/build_zone_tileset.gd) are one atlas with a "tiles"
## map of names to atlas coords; other tilesets (the placeholder tiles) have
## one source per tile, named after it.
static func tile_ids(ts: TileSet) -> Dictionary:
	var ids := {}
	if ts.has_meta(&"tiles"):
		var sid := ts.get_source_id(0)
		var tiles: Dictionary = ts.get_meta(&"tiles")
		for tile_name: String in tiles:
			ids[tile_name] = [sid, tiles[tile_name]]
		return ids
	for i in ts.get_source_count():
		var sid := ts.get_source_id(i)
		ids[ts.get_source(sid).resource_name] = [sid, Vector2i.ZERO]
	return ids


func _set_tile(layer: TileMapLayer, ids: Dictionary, cell: Vector2i, tile_name: String) -> void:
	if not ids.has(tile_name):
		push_warning("Tileset has no tile " + tile_name)
		return
	var id: Array = ids[tile_name]
	layer.set_cell(cell, id[0], id[1])


func _place_decoration(root: Node, parent: Node, asset: String, cell: Vector2i, offset: Vector2, style: String) -> void:
	var dirs: Array = DECOR_DIRS.get(style, []).duplicate()
	for zone: String in DECOR_DIRS:
		for dir: String in DECOR_DIRS[zone]:
			if dir not in dirs:
				dirs.append(dir)
	var tex := _decor_texture(dirs, asset)
	if tex == null:
		push_warning("No decoration called " + asset)
		return
	var sprite := Sprite2D.new()
	sprite.name = asset.validate_node_name()
	sprite.texture = tex
	sprite.offset = Vector2(0, -tex.get_height() / 2.0)  # Bottom-centre anchor.
	sprite.scale = Vector2(HOUSE_SCALE, HOUSE_SCALE)
	sprite.position = Vector2(cell.x * TILE + TILE / 2.0, (cell.y + 1) * TILE) + offset
	parent.add_child(sprite, true)
	sprite.owner = root
	if asset in LIGHT_DECOR.get(style, []):
		sprite.material = _additive()
	if FLICKER_GLOWS.has(asset):
		var spec: Array = FLICKER_GLOWS[asset]
		var glow_tex := _decor_texture(dirs, spec[0])
		if glow_tex:
			var glow := Sprite2D.new()
			glow.name = "Glow"
			glow.texture = glow_tex
			glow.position = spec[1]  # The sprite's origin is its image's bottom centre.
			glow.material = _additive()
			glow.set_script(load(FLICKER_SCRIPT))
			sprite.add_child(glow, true)
			glow.owner = root
	if PROP_TOPS.has(asset):
		_place_prop_top(root, sprite, PROP_TOPS[asset])
	if asset in CLIMBABLE:
		var ladder := _spawn(root, root.get_node("Entities"), _scenes["ladder"], sprite.position)
		ladder.set("height", tex.get_height() * HOUSE_SCALE)


## Props the cat can stand on (PropTop): each one's surface in its image's
## pixels, [y, first x, last x]. One-way, and only the cat collides with
## them (the prop_tops physics layer): enemies, bales, shots and the rest
## pass through, and the baker's spawn points and the maps ignore them.
const PROP_TOPS := {
	"Bookcase": [0, 0, 21],
	"Piano": [0, 0, 27],
	"Dresser": [0, 0, 27],
	"Fireplace": [0, 0, 29],
	"Desk": [3, 0, 27],
	"Table": [5, 0, 29],
	"GrandfatherClock": [2, 1, 9],
	"Range": [0, 0, 31],
	"Sink": [5, 1, 20],
	"Sofa": [0, 2, 33],
	"Armchair": [0, 1, 13],
	"HallTable": [0, 0, 23],
	"DisplayCase": [0, 0, 33],
	"ToyChest": [6, 0, 27],
	"PottingBench": [11, 0, 35],
	"SashWindow": [28, 7, 22],  # the sill, between the curtains
}


func _place_prop_top(root: Node, sprite: Sprite2D, surface: Array) -> void:
	var tex := sprite.texture
	var top := StaticBody2D.new()
	top.name = "Top"
	top.set_script(load("res://scripts/world/prop_top.gd"))
	var shape := CollisionShape2D.new()
	shape.name = "Shape"
	var rect := RectangleShape2D.new()
	var width: float = surface[2] - surface[1] + 1
	rect.size = Vector2(width, 2.0)  # 4 px, at the sprite's 2x
	shape.shape = rect
	shape.one_way_collision = true
	# The sprite's origin is its image's bottom centre.
	shape.position = Vector2(surface[1] + width / 2.0 - tex.get_width() / 2.0, surface[0] + 1.0 - tex.get_height())
	sprite.add_child(top, true)
	top.owner = root
	top.add_child(shape, true)
	shape.owner = root


## The first image called `asset` in `dirs`, or null.
func _decor_texture(dirs: Array, asset: String) -> Texture2D:
	for dir: String in dirs:
		if ResourceLoader.exists(dir + asset + ".png"):
			return load(dir + asset + ".png")
	return null


var _additive_material: CanvasItemMaterial

## One additive-blend material shared by every light in the room.
func _additive() -> CanvasItemMaterial:
	if _additive_material == null:
		_additive_material = CanvasItemMaterial.new()
		_additive_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _additive_material


# --- Pulley crates ---------------------------------------------------------------

## Each block of C cells becomes one pulley crate, resting where the block is.
## It's hauled up into the shaft of open cells above it; the pulley hangs from
## the top of the shaft.
func _place_crates(root: Node, parent: Node, lines: PackedStringArray, cells: Array[Vector2i]) -> void:
	var grid := Grid.new(lines)
	var count := 0
	for rect in _blocks(cells):
		# The shaft: open cells above the crate's left column, up to the ceiling.
		var shaft := 0
		var y := rect.position.y - 1
		while y >= 0 and not grid.solid(rect.position.x, y) and not grid.is_char(rect.position.x, y, DASH):
			shaft += 1
			y -= 1
		var crate: Node2D = _spawn(root, parent, _scenes["C"], Vector2(rect.position * TILE))
		count += 1
		crate.name = "PulleyCrate%d" % count
		crate.set("size_cells", rect.size)
		crate.set("travel", float(shaft * TILE) - PULLEY_ROOM)
		crate.set("pulley_y", float(-shaft * TILE))
		# Neighbouring crates take turns rather than moving together.
		crate.set("phase_offset", (count - 1) * 0.7)
		if shaft * TILE - PULLEY_ROOM <= Player.BODY_HEIGHT + 2.0:
			push_warning("Pulley crate at %s has a %d-cell shaft; it needs at least 3 to let the cat under" % [rect.position, shaft])


# --- Sewer: water, rafts, gates, valves, vents -----------------------------------

## Each connected block of water cells becomes one Water pool; each run of
## raft cells along a row becomes a raft on the pool it's in.
func _place_water(root: Node, parent: Node, water_cells: Array[Vector2i], raft_cells: Array[Vector2i], lily_cells: Array[Vector2i]) -> Array[Node2D]:
	var pools: Array[Node2D] = []
	for rect in _blocks(water_cells):
		var pool := _spawn(root, parent, _scenes["~"], Vector2(rect.position * TILE))
		pool.name = "Water%d" % (pools.size() + 1)
		pool.set("size_cells", rect.size)
		pools.append(pool)
		var filled := 0
		for cell in water_cells:
			if rect.has_point(cell):
				filled += 1
		if filled != rect.get_area():
			push_warning("Water at %s isn't a rectangle; it fills its whole bounding box" % rect.position)
	var count := 0
	var floaters: Array = []
	for rect in _blocks(raft_cells):
		floaters.append([rect, false])
	for rect in _blocks(lily_cells):
		floaters.append([rect, true])
	for f: Array in floaters:
		var rect: Rect2i = f[0]
		var lily: bool = f[1]
		count += 1
		if rect.size.y > 1:
			push_warning("Raft at %s is more than one row tall" % rect.position)
		var raft := _spawn(root, parent, _scenes["F"], Vector2(rect.position * TILE))
		raft.name = ("LilyPad%d" if lily else "Raft%d") % count
		raft.set("width_cells", rect.size.x)
		if lily:
			raft.set("sinks", true)
			raft.set("freeboard", 3.0)
			raft.set("sink", 1.0)
		for pool in pools:
			var area := Rect2i(Vector2i(pool.position / TILE), pool.get("size_cells"))
			if area.encloses(rect):
				raft.set("water", NodePath("../" + pool.name))
	return pools


func _place_gates(root: Node, parent: Node, cells: Array[Vector2i]) -> Array[Node2D]:
	var gates: Array[Node2D] = []
	for rect in _blocks(cells):
		var gate := _spawn(root, parent, _scenes["G"], Vector2(rect.position * TILE))
		gate.name = "SluiceGate%d" % (gates.size() + 1)
		gate.set("size_cells", rect.size)
		gates.append(gate)
	return gates


## Each valve works the nearest gate (gate valves) or pool (drain valves).
func _place_valves(root: Node, parent: Node, valves: Array, gates: Array[Node2D], pools: Array[Node2D]) -> void:
	var count := 0
	for v: Array in valves:
		var cell: Vector2i = v[0]
		var kind: int = v[1]
		count += 1
		var feet := Vector2(cell.x * TILE + TILE / 2.0, (cell.y + 1) * TILE)
		var valve := _spawn(root, parent, _scenes["V"], feet)
		valve.name = "Valve%d" % count
		valve.set("kind", kind)
		var targets: Array[Node2D] = gates if kind == Valve.Kind.GATE else pools
		var best: Node2D = null
		var best_distance := INF
		for t in targets:
			var size := Vector2(t.get("size_cells")) * TILE
			var d := feet.distance_to(t.position + size / 2.0)
			if d < best_distance:
				best = t
				best_distance = d
		if best:
			valve.set("target", NodePath("../" + best.name))
		else:
			push_warning("Valve at %s has nothing to work" % cell)


## How many cells are open from (x, y) upwards, counting (x, y) itself.
static func _open_cells_up(lines: PackedStringArray, x: int, y: int) -> int:
	var grid := Grid.new(lines)
	var n := 1
	while y - n >= 0 and not grid.solid(x, y - n) and not grid.is_char(x, y - n, DASH):
		n += 1
	return n


## Connected blocks of cells (4-neighbour), as their bounding rectangles.
static func _blocks(cells: Array[Vector2i]) -> Array[Rect2i]:
	var todo := {}
	for cell in cells:
		todo[cell] = true
	var out: Array[Rect2i] = []
	for start: Vector2i in cells:
		if not todo.has(start):
			continue
		var rect := Rect2i(start, Vector2i.ONE)
		var stack: Array[Vector2i] = [start]
		todo.erase(start)
		while not stack.is_empty():
			var c: Vector2i = stack.pop_back()
			rect = rect.merge(Rect2i(c, Vector2i.ONE))
			for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if todo.has(c + d):
					todo.erase(c + d)
					stack.append(c + d)
		out.append(rect)
	return out


## Cracked floor: one for each block of K cells.
func _place_cracked(root: Node, parent: Node, cells: Array[Vector2i]) -> void:
	var count := 0
	for rect in _blocks(cells):
		count += 1
		var floor := _spawn(root, parent, _scenes["K"], Vector2(rect.position) * TILE)
		floor.name = "CrackedFloor%d" % count
		floor.set("size_cells", rect.size)
		if rect.size.x < 2:
			push_warning("Cracked floor at %s is too narrow for the cat to fall through" % rect.position)


## A healing beam in its zone's light, as tall as the room there: up to solid
## ground if that's within SUN_TALL cells, or else that high, fading out.
const SUN_TALL := 12

func _place_sun(root: Node, zone: String, lines: PackedStringArray, cell: Vector2i, count: int) -> void:
	var beam := _spawn(root, root.get_node("Entities"), _scenes["sun"], Vector2(cell.x * TILE + TILE / 2.0, (cell.y + 1) * TILE))
	beam.name = "HealingBeam%d" % count
	var up := 0
	while up < SUN_TALL and cell.y - up >= 0 and not (cell.x < lines[cell.y - up].length() and lines[cell.y - up][cell.x] == "#"):
		up += 1
	beam.set("zone", zone)
	beam.set("open_top", up == SUN_TALL or cell.y - up < 0)
	beam.set("tall", float(up * TILE))


# --- Dark Forest: thorn walls, pressure roots, bees -------------------------------

## Blocks of Z cells become thorn walls; each O cell a pressure root holding
## the nearest one open.
func _place_thorn_walls(root: Node, parent: Node, wall_cells: Array[Vector2i], root_cells: Array[Vector2i]) -> void:
	var walls: Array[Node2D] = []
	for rect in _blocks(wall_cells):
		var wall := _spawn(root, parent, _scenes["Z"], Vector2(rect.position * TILE))
		wall.name = "ThornWall%d" % (walls.size() + 1)
		wall.set("size_cells", rect.size)
		walls.append(wall)
	var count := 0
	for cell in root_cells:
		count += 1
		var feet := Vector2(cell.x * TILE + TILE / 2.0, (cell.y + 1) * TILE)
		var r := _spawn(root, parent, _scenes["O"], feet)
		r.name = "PressureRoot%d" % count
		var best: Node2D = null
		var best_distance := INF
		for w in walls:
			var d := feet.distance_to(w.position + Vector2(w.get("size_cells")) * TILE / 2.0)
			if d < best_distance:
				best = w
				best_distance = d
		if best:
			r.set("target", NodePath("../" + best.name))
		else:
			push_warning("Pressure root at %s has no thorn wall" % cell)


## A decor file line: bees left|right|up|down x y length [interval]
func _place_hive(root: Node, parts: PackedStringArray) -> void:
	if parts.size() < 5:
		push_warning("bees needs: left|right|up|down x y length [interval]")
		return
	var dirs := {"left": Vector2i.LEFT, "right": Vector2i.RIGHT, "up": Vector2i.UP, "down": Vector2i.DOWN}
	if not dirs.has(parts[1]):
		push_warning("bees: unknown direction " + parts[1])
		return
	var entities := root.get_node("Entities")
	var cell := Vector2i(int(parts[2]), int(parts[3]))
	var hive := _spawn(root, entities, _scenes["bees"], Vector2(cell) * TILE + Vector2.ONE * TILE / 2.0)
	var count := 0
	for n in entities.get_children():
		if n is BeeHive:
			count += 1
	hive.name = "BeeHive%d" % count
	hive.set("direction", dirs[parts[1]])
	hive.set("length_cells", int(parts[4]))
	if parts.size() >= 6:
		hive.set("interval", float(parts[5]))
	hive.set("phase_offset", (count - 1) * 1.1)


func _place_path(root: Node, parts: PackedStringArray) -> void:
	if parts.size() < 6 or parts[1] not in ["loop", "pingpong"] or (parts.size() - 2) % 2 != 0:
		push_warning("path needs: loop|pingpong x0 y0 x1 y1 ...")
		return
	var entities := root.get_node("Entities")
	var path := BeetlePath.new()
	var count := 1
	for n in entities.get_children():
		if n is BeetlePath:
			count += 1
	path.name = "BeetlePath%d" % count
	path.loop = parts[1] == "loop"
	var points := PackedVector2Array()
	for i in range(2, parts.size(), 2):
		points.append(Vector2(int(parts[i]), int(parts[i + 1])) * TILE + Vector2.ONE * TILE / 2.0)
	path.points = points
	_add(root, entities, path)


# --- Park: bouncers ----------------------------------------------------------------

## Runs of M (mushroom) or J (trampoline) cells, cut into 2-cell bouncers.
func _place_bouncers(root: Node, parent: Node, cells: Dictionary) -> void:
	var count := 0
	for key: String in cells:
		var cells_of: Array[Vector2i] = cells[key]
		for rect in _blocks(cells_of):
			if rect.size.y > 1 or rect.size.x % 2:
				push_warning("Bouncer at %s: use runs of 2, 4... cells along one row" % rect.position)
			for x in range(rect.position.x, rect.end.x - 1, 2):
				count += 1
				var b := _spawn(root, parent, _scenes["M"], Vector2(x, rect.position.y) * TILE)
				b.name = "Bouncer%d" % count
				b.set("kind", Bouncer.Kind.TRAMPOLINE if key == "J" else Bouncer.Kind.MUSHROOM)


# --- Rooftop: wind ----------------------------------------------------------------

## A decor file line: wind left|right steady|gust x0 y0 x1 y1
func _place_wind(root: Node, parts: PackedStringArray) -> void:
	if parts.size() < 7:
		push_warning("wind needs: left|right steady|gust x0 y0 x1 y1")
		return
	var entities := root.get_node("Entities")
	var start := Vector2i(int(parts[3]), int(parts[4]))
	var size := Vector2i(int(parts[5]), int(parts[6])) - start + Vector2i.ONE
	var zone := _spawn(root, entities, _scenes["wind"], Vector2(start * TILE))
	var count := 0
	for n in entities.get_children():
		if n is WindZone:
			count += 1
	zone.name = "Wind%d" % count
	zone.set("size_cells", size)
	zone.set("direction", -1 if parts[1] == "left" else 1)
	zone.set("gusting", parts[2] == "gust")
	zone.set("phase_offset", (count - 1) * 1.3)


# --- Barn: hoists and hay bales ---------------------------------------------------

## Runs of H cells become hoist platforms, linked in pairs left to right.
func _place_hoists(root: Node, parent: Node, lines: PackedStringArray, cells: Array[Vector2i]) -> void:
	var platforms := _blocks(cells)
	platforms.sort_custom(func(a: Rect2i, b: Rect2i) -> bool:
		return a.position.x < b.position.x if a.position.x != b.position.x else a.position.y < b.position.y)
	if platforms.size() % 2 == 1:
		push_warning("Hoist platform at %s has no partner" % platforms[-1].position)
	var grid := Grid.new(lines)
	for i in range(0, platforms.size() - 1, 2):
		var a := platforms[i]
		var b := platforms[i + 1]
		var room_a := _hoist_room(grid, a)  # [cells down, cells up, ceiling row]
		var room_b := _hoist_room(grid, b)
		var pair := _spawn(root, parent, _scenes["H"], Vector2.ZERO)
		pair.name = "Hoist%d" % (i / 2 + 1)
		pair.set("a_start", Vector2(a.position * TILE))
		pair.set("b_start", Vector2(b.position * TILE))
		pair.set("a_width", a.size.x)
		pair.set("b_width", b.size.x)
		pair.set("a_pulley_y", float(room_a[2] * TILE))
		pair.set("b_pulley_y", float(room_b[2] * TILE))
		# A goes down as far as B can go up, and the other way round.
		pair.set("max_offset", float(mini(room_a[0], room_b[1]) * TILE))
		pair.set("min_offset", -float(mini(room_a[1], room_b[0]) * TILE))


## How far a hoist platform can travel: open cells below it, open cells
## above it less two (room for the pulley and the cat), and the row just
## under the ceiling, where the pulley hangs.
static func _hoist_room(grid: Grid, rect: Rect2i) -> Array:
	var down := 1 << 20
	var up := 1 << 20
	var ceiling := 0
	for x in range(rect.position.x, rect.end.x):
		var d := 0
		while rect.position.y + d + 1 < grid.h and not grid.solid(x, rect.position.y + d + 1) \
				and not grid.is_char(x, rect.position.y + d + 1, DASH):
			d += 1
		var u := 0
		while rect.position.y - u - 1 >= 0 and not grid.solid(x, rect.position.y - u - 1):
			u += 1
		down = mini(down, d)
		up = mini(up, u)
		if x == rect.position.x + rect.size.x / 2:
			ceiling = rect.position.y - u
	return [down, maxi(0, up - 2), ceiling]


## Blocks of B cells are cut into 2x2 hay bales, blocks of T cells into
## 2x4 strapped stacks (which can't be pushed and weigh 2).
func _place_bales(root: Node, parent: Node, cells: Array[Vector2i], size: Vector2i) -> void:
	var strapped := size.y > 2
	var count := 0
	for rect in _blocks(cells):
		if rect.size.x % size.x or rect.size.y % size.y:
			push_warning("Bales at %s: the block should be a multiple of %s cells" % [rect.position, size])
		for y in range(rect.position.y, rect.end.y - size.y + 1, size.y):
			for x in range(rect.position.x, rect.end.x - size.x + 1, size.x):
				count += 1
				var bale := _spawn(root, parent, _scenes["B"], Vector2(x, y) * TILE)
				bale.name = ("StrappedBales%d" if strapped else "HayBale%d") % count
				bale.set("size_cells", size)
				if strapped:
					bale.set("weight", 2)
					bale.set("pushable", false)


# --- Creatures -------------------------------------------------------------------

func _place_creatures(root: Node, parent: Node, slots: Array[Vector2i]) -> void:
	if slots.is_empty():
		return
	# Bottom row first (where the player usually arrives), then left to right.
	slots.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.y > b.y if a.y != b.y else a.x < b.x)
	var ids := Bestiary.all_ids()
	if slots.size() != ids.size():
		push_warning("%d E slots for %d creatures" % [slots.size(), ids.size()])
	for i in mini(slots.size(), ids.size()):
		var feet := Vector2(slots[i].x * TILE + TILE / 2.0, (slots[i].y + 1) * TILE)
		_spawn_creature(root, parent, ids[i], feet)


# --- Portal spawn points ---------------------------------------------------------

## Cells the cat can't pass (for finding the way in from a portal).
const SPAWN_BLOCKS := "#S/\\CGZBTH"
## Ground that's safe to stand on, and things not to stand near.
const SPAWN_GROUND := "#-"
const SPAWN_HAZARDS := "^!~FLWMJYUX"


## The map's portals as tools/world.py names them: {id: [side, start, length]}.
static func find_portals(lines: PackedStringArray) -> Dictionary:
	var h := lines.size()
	var w := 0
	for line in lines:
		w = maxi(w, line.length())
	var cell := func(x: int, y: int) -> String:
		return lines[y][x] if x < lines[y].length() else " "
	var out := {}
	for side in ["N", "S", "W", "E"]:
		var count := w if side in ["N", "S"] else h
		var run_start := -1
		for i in range(1, count):
			var open := false
			if i < count - 1:
				var c: String = cell.call(i, 0) if side == "N" else cell.call(i, h - 1) if side == "S" \
						else cell.call(0, i) if side == "W" else cell.call(w - 1, i)
				open = not c in "#SK"
			if open and run_start < 0:
				run_start = i
			elif not open and run_start >= 0:
				out["%s%d" % [side, run_start]] = [side, run_start, i - run_start]
				run_start = -1
	return out


## A spawn point for each portal: the nearest safe place to stand, by the
## way in from the opening.
func _place_portal_spawns(room_name: String, spawns: Node2D, lines: PackedStringArray) -> void:
	var h := lines.size()
	var w := 0
	for line in lines:
		w = maxi(w, line.length())
	var at := func(x: int, y: int) -> String:
		if x < 0 or y < 0 or y >= h:
			return "#"
		return lines[y][x] if x < lines[y].length() else ("#" if x >= w else " ")
	var safe := func(x: int, y: int) -> bool:
		if x < 2 or x > w - 3 or y < 1 or y > h - 2:
			return false
		for dx in [-1, 0, 1]:
			if not String(at.call(x + dx, y + 1)) in SPAWN_GROUND:
				return false
			for dy in [0, -1]:
				if String(at.call(x + dx, y + dy)) in SPAWN_BLOCKS or String(at.call(x + dx, y + dy)) in SPAWN_GROUND:
					return false
		for dy in range(-3, 4):
			for dx in range(-3, 4):
				if String(at.call(x + dx, y + dy)) in SPAWN_HAZARDS:
					return false
		return true
	for pid: String in find_portals(lines):
		var p: Array = find_portals(lines)[pid]
		var mid: int = p[1] + p[2] / 2
		var bottom: int = p[1] + p[2] - 1
		var start: Vector2i
		match p[0]:
			"N": start = Vector2i(mid, 1)
			"S": start = Vector2i(mid, h - 2)
			"W": start = Vector2i(1, bottom)
			_: start = Vector2i(w - 2, bottom)
		# Breadth first through open cells from the opening: the first safe
		# spot found is the nearest by the way in.
		var seen := {start: true}
		var queue: Array[Vector2i] = [start]
		var found := Vector2i(-1, -1)
		while not queue.is_empty():
			var c: Vector2i = queue.pop_front()
			if safe.call(c.x, c.y):
				found = c
				break
			for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var n := c + d
				if n.x < 0 or n.y < 0 or n.x >= w or n.y >= h or seen.has(n) or String(at.call(n.x, n.y)) in SPAWN_BLOCKS:
					continue
				seen[n] = true
				queue.append(n)
		if found.x < 0:
			push_warning("%s: no safe spawn point near portal %s" % [room_name, pid])
			continue
		var marker := Marker2D.new()
		marker.name = "Portal" + pid
		marker.position = Vector2(found.x * TILE + TILE / 2.0, (found.y + 1) * TILE)
		_add(spawns.owner, spawns, marker)


## An "enemy <id> x y [rank]" decor line: a creature placed in the room.
func _place_enemy(root: Node, parts: PackedStringArray) -> void:
	var id := parts[1]
	if Bestiary.load_frames(id) == null:
		push_error("enemy: unknown creature " + id)
		return
	var ranks := {"normal": Enemy.Rank.NORMAL, "elite": Enemy.Rank.ELITE, "ultra": Enemy.Rank.ULTRA}
	var rank_name := parts[4] if parts.size() > 4 else "normal"
	if not ranks.has(rank_name):
		push_error("enemy: unknown rank " + rank_name)
		return
	var feet := Vector2(int(parts[2]) * TILE + TILE / 2.0, (int(parts[3]) + 1) * TILE)
	var movement := BestiaryEnemy.movement_for(id)
	var pos := feet
	if movement == BestiaryEnemy.Movement.FLY:
		pos.y -= FLYER_HEIGHT
	var entities := root.get_node("Entities")
	var n := entities.get_children().filter(func(e: Node) -> bool:
		return e is BestiaryEnemy and e.creature_id == id).size()
	var enemy := _spawn(root, entities, _scenes["E"], pos)
	enemy.name = "%s%d" % [id.to_pascal_case(), n + 1]
	enemy.set("creature_id", id)
	enemy.set("movement", movement)
	enemy.set("rank", ranks[rank_name])
	if parts.size() > 6 and parts[5] == "named":
		enemy.set("foe_id", parts[6])
		enemy.name = parts[6].to_pascal_case()


## A room's ambush (Ambush), and its gates and waves, which come after it.
func _place_ambush(root: Node, parts: PackedStringArray) -> void:
	var entities := root.get_node("Entities")
	if parts[0] == "ambush":
		var made := _spawn(root, entities, _scenes["ambush"], Vector2(int(parts[2]), int(parts[3])) * TILE) as Ambush
		made.name = parts[1].to_pascal_case() + "Ambush"
		made.ambush_id = parts[1]
		made.size_cells = Vector2i(int(parts[4]), int(parts[5]))
		return
	var all := entities.find_children("*", "Ambush", false, false)
	if all.is_empty():
		push_error("%s: put it after the ambush it's for" % parts[0])
		return
	var ambush := all[-1] as Ambush
	if parts[0] == "shut":
		ambush.gates.append(Rect2i(int(parts[1]), int(parts[2]), int(parts[3]), int(parts[4])))
		return
	var ranks := {"normal": Enemy.Rank.NORMAL, "elite": Enemy.Rank.ELITE, "ultra": Enemy.Rank.ULTRA}
	var rank_name := parts[5] if parts.size() > 5 else "normal"
	if Bestiary.load_frames(parts[2]) == null or not ranks.has(rank_name):
		push_error("wave: unknown creature or rank: %s %s" % [parts[2], rank_name])
		return
	var cell := Vector2(int(parts[3]), int(parts[4]))
	var flies := BestiaryEnemy.movement_for(parts[2]) == BestiaryEnemy.Movement.FLY
	var at := (cell + Vector2(0.5, 0.5 if flies else 1.0)) * TILE
	ambush.foes.append({"wave": int(parts[1]), "id": parts[2], "at": at - ambush.position, "rank": ranks[rank_name]})


## An NPC, item, usable object, locked door, spot to reach, thing to break or
## lesson ("npc", "item", "object", "door", "spot", "breakable" and "lesson").
func _place_quest_thing(root: Node, parts: PackedStringArray) -> void:
	var kind := parts[0]
	var cell := Vector2i(int(parts[2]), int(parts[3]))
	var at := Vector2(cell.x * TILE + TILE / 2.0, (cell.y + 1) * TILE)
	if kind in ["door", "spot", "lesson"]:
		at = Vector2(cell * TILE)
	var thing := _spawn(root, root.get_node("Entities"), _scenes[kind], at)
	thing.set(kind + "_id", parts[1])
	match kind:
		"npc":
			thing.name = "Npc" + parts[1].to_pascal_case()
		"item":
			# Its name's part of what's saved when it's picked up: where it is.
			thing.name = "Item%s_%d_%d" % [parts[1].to_pascal_case(), cell.x, cell.y]
		"object":
			thing.name = parts[1].to_pascal_case()
			if parts.size() > 4:
				thing.set("width", float(parts[4]))
		"door":
			thing.name = parts[1].to_pascal_case() + "Door"
			thing.set("size_cells", Vector2i(int(parts[4]), int(parts[5])))
		"spot":
			thing.name = parts[1].to_pascal_case() + "Spot"
			thing.set("size_cells", Vector2i(int(parts[4]), int(parts[5])))
		"lesson":
			thing.name = parts[1].to_pascal_case() + "Lesson"
			thing.set("size_cells", Vector2i(int(parts[4]), int(parts[5])))
		"breakable":
			thing.name = parts[1].to_pascal_case()
			if parts.size() > 5:
				thing.position += Vector2(float(parts[4]), float(parts[5]))


func _spawn_creature(root: Node, parent: Node, id: String, feet: Vector2) -> void:
	var movement := BestiaryEnemy.movement_for(id)
	var pos := feet
	if movement == BestiaryEnemy.Movement.FLY:
		pos.y -= FLYER_HEIGHT
	var enemy := _spawn(root, parent, _scenes["E"], pos)
	enemy.name = id.to_pascal_case()
	enemy.set("creature_id", id)
	enemy.set("movement", movement)
	if movement == BestiaryEnemy.Movement.FLY:
		enemy.set("move_speed", 30.0)

	var label := Label.new()
	label.name = enemy.name + "Label"
	label.text = id
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.position = Vector2(feet.x - 48, feet.y - 112)
	label.size = Vector2(96, 12)
	label.add_theme_font_size_override("font_size", 8)
	label.add_theme_color_override("font_color", Color(1, 1, 1, 0.7))
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 3)
	_add(root, parent, label)


func _spawn(root: Node, parent: Node, scene: PackedScene, pos: Vector2) -> Node2D:
	var node: Node2D = scene.instantiate()
	node.position = pos
	parent.add_child(node, true)
	node.owner = root
	return node


func _add(root: Node, parent: Node, node: Node) -> void:
	parent.add_child(node)
	node.owner = root


func _get_or_build_tileset() -> TileSet:
	if ResourceLoader.exists(TILESET_PATH):
		return load(TILESET_PATH)
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	ts.add_physics_layer()  # 0: world (layer 1)
	ts.set_physics_layer_collision_layer(0, 1)
	ts.set_physics_layer_collision_mask(0, 0)
	ts.add_physics_layer()  # 1: one-way platforms (layer 7)
	ts.set_physics_layer_collision_layer(1, 64)
	ts.set_physics_layer_collision_mask(1, 0)

	var source := TileSetAtlasSource.new()
	source.texture = load(ATLAS_PATH)
	source.texture_region_size = Vector2i(TILE, TILE)
	source.create_tile(SOLID)
	source.create_tile(ONE_WAY)
	source.create_tile(SLOPE_UP)
	source.create_tile(SLOPE_DOWN)
	ts.add_source(source, 0)

	var h := TILE / 2.0
	var solid := source.get_tile_data(SOLID, 0)
	solid.add_collision_polygon(0)
	solid.set_collision_polygon_points(0, 0, PackedVector2Array([
		Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)]))
	var one_way := source.get_tile_data(ONE_WAY, 0)
	one_way.add_collision_polygon(1)
	one_way.set_collision_polygon_points(1, 0, PackedVector2Array([
		Vector2(-h, -h), Vector2(h, -h), Vector2(h, -h + 4), Vector2(-h, -h + 4)]))
	one_way.set_collision_polygon_one_way(1, 0, true)
	var up := source.get_tile_data(SLOPE_UP, 0)
	up.add_collision_polygon(0)
	up.set_collision_polygon_points(0, 0, PackedVector2Array([Vector2(-h, h), Vector2(h, -h), Vector2(h, h)]))
	var down := source.get_tile_data(SLOPE_DOWN, 0)
	down.add_collision_polygon(0)
	down.set_collision_polygon_points(0, 0, PackedVector2Array([Vector2(-h, -h), Vector2(h, h), Vector2(-h, h)]))

	DirAccess.make_dir_recursive_absolute("res://resources/tilesets")
	var err := ResourceSaver.save(ts, TILESET_PATH)
	print("Built tileset ", TILESET_PATH, ": ", error_string(err))
	return ts
