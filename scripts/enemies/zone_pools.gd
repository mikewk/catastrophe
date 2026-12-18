class_name ZonePools
extends RefCounted
## Which enemies each zone can call in as reinforcements (eye_blood): the
## zone's enemy types, called at normal rank. A first guess from each zone's
## look; edit freely. Only types that can turn up anywhere and come for the
## cat are listed (no mimics, eyes, fungi, bonepiles, ceiling-hangers, wall
## walkers or bosses).
##
## An eye_blood uses its own `reinforcements` list (BestiaryEnemy, set in the
## editor) when it has one, otherwise its room's zone's (Room.zone, or worked
## out from a test room's file name, test_<zone>); a room with no zone (the AI
## arena) uses every type in MOBILE.

const POOLS := {
	"alley": ["rat_grey", "rat_plague", "crow_black", "slime_green", "grub_pale"],
	"basement": ["rat_grey", "spider_venom", "cube_gel", "ooze_rot", "grub_pale", "ghost_pale", "jelly_frost"],
	"sewer": ["ooze_rot", "ooze_brine", "slime_green", "rat_plague", "grub_rot", "snake_venom", "beetle_venom",
			"jelly_venom"],
	"house": ["rat_grey", "ghost_pale", "spider_venom", "wisp_arcane", "slime_green", "imp_ember"],
	"barn": ["rat_grey", "crow_black", "snake_venom", "beetle_venom", "grub_pale"],
	"rooftop": ["crow_black", "crow_plague", "bat_void", "wisp_ember", "skull_ember", "imp_ember"],
	"park": ["slime_green", "grub_pale", "snake_venom", "beetle_venom", "crow_black", "jelly_venom"],
	"dark_forest": ["ghost_pale", "ghost_void", "wisp_arcane", "skull_void", "skeleton_bone",
			"skeleton_cursed", "shade_void", "shade_blood", "spider_venom", "snake_void", "imp_void"],
}

## Every finished type that can be called in anywhere (the pool for a room
## with no zone).
const MOBILE := [
	"slime_green", "slime_blood", "slime_void", "ooze_rot", "ooze_brine", "cube_gel",
	"bat_void", "ghost_pale", "ghost_void", "wisp_arcane", "wisp_ember", "spider_venom",
	"beetle_venom", "rat_grey", "rat_plague", "grub_pale", "grub_rot", "snake_venom",
	"snake_void", "crow_black", "crow_plague", "skull_ember", "skull_void",
	"skeleton_bone", "skeleton_cursed", "shade_void", "shade_blood",
	"jelly_frost", "jelly_venom", "imp_ember", "imp_void",
]


## The types `caller` can call in.
static func pool_for(caller: Node) -> Array:
	var own: PackedStringArray = caller.get("reinforcements") if caller.get("reinforcements") != null else PackedStringArray()
	if not own.is_empty():
		return Array(own)
	var zone := zone_of(caller)
	return POOLS.get(zone, MOBILE)


## The zone of the room `node` is in: its `zone`, or a test room's name.
static func zone_of(node: Node) -> String:
	var at := node
	while at and not at is Room:
		at = at.get_parent()
	if at == null:
		return ""
	var room := at as Room
	if room.zone != "":
		return room.zone
	var file := room.scene_file_path.get_file().get_basename()
	return file.trim_prefix("test_") if file.begins_with("test_") else ""
