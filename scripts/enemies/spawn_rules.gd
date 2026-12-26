class_name SpawnRules
extends RefCounted
## How near a room's spawn points (where the cat comes back after dying: one
## by each portal, and Default) an enemy may be placed. Meeting an enemy
## straight away is fine, but the cat must have time to react: an enemy has
## to need at least REACT seconds to land a hit on a cat standing at the
## spawn point, and is never nearer than MIN_DISTANCE.
##
## Each type's threat, at normal rank (THREATS): how fast it closes in on
## the cat (`move`, px/s; 0 for one that stays put), how far its melee
## attack reaches (`reach`, px) after its wind-up (`windup`, s), and for a
## ranged attack, the range it fires from (`range`, px), how fast the shot
## flies (`shot`, px/s) and its own wind-up (`shot_windup`). The time to a
## hit from distance d:
##   melee:  (d - reach) / move + windup            (a still one: never, past its reach)
##   ranged: (d - range) / move + shot_windup + min(d, range) / shot
## Speeds scale with rank (Enemy.RANK_SPEED, or a type's `rank_speed`).
## These are worked out from the AI scripts' numbers and leaned on the safe
## side; update a type's line when its AI changes.
##
## Save points are stricter: no enemy may be placed within its attack
## distance (`attack`, px; by rank if it's a list) of a cat bed, however long
## its attack would take. That's how far off it goes for the cat from: where
## it lunges, leaps, dives, shoots or casts from, or where it starts its rush
## (a rat, a grub). For one that only drifts or hops after the cat to touch
## it, it's just its touch. It's measured in a straight line, walls or no,
## and it's all on top of the rules above.
##
## Healing beams and NPCs go by the same rule as beds.
##
## The room baker won't bake a room with an enemy too near its bed, and warns
## of one too near any other spawn point (tools/bake_room.gd); the smoke
## tests check the test world for both.

const TILE := 16.0
const REACT := 1.0
const MIN_DISTANCE := 6.0 * TILE
## The spawn point at a room's cat bed (the baker names it).
const BED := &"Bed"

const THREATS := {
	"slime_green": {"attack": 80.0, "move": 50.0, "reach": 64.0, "windup": 0.4},
	"slime_blood": {"attack": 128.0, "move": 70.0, "reach": 96.0, "windup": 0.4},
	"slime_void": {"attack": 96.0, "move": 60.0, "reach": 16.0, "windup": 0.5},
	"ooze_rot": {"attack": 176.0, "move": 18.0, "reach": 12.0, "windup": 0.0},
	"ooze_brine": {"attack": 176.0, "move": 22.0, "reach": 12.0, "windup": 0.0, "range": 120.0, "shot": 120.0, "shot_windup": 1.5},
	"cube_gel": {"attack": 56.0, "move": 18.0, "reach": 32.0, "windup": 1.5},
	"bat_brown": {"attack": 112.0, "move": 40.0, "reach": 12.0, "windup": 0.0, "range": 112.0, "shot": 210.0, "shot_windup": 1.0},
	"bat_void": {"attack": 144.0, "move": 48.0, "reach": 12.0, "windup": 0.0, "range": 144.0, "shot": 170.0, "shot_windup": 1.5},
	"ghost_pale": {"attack": 12.0, "move": 42.0, "reach": 12.0, "windup": 0.0},
	"ghost_void": {"attack": [64.0, 80.0, 48.0], "move": 22.0, "reach": 64.0, "windup": 2.0},
	"wisp_arcane": {"attack": 160.0, "move": 30.0, "reach": 12.0, "windup": 0.0, "range": 160.0, "shot": 45.0, "shot_windup": 1.0},
	"wisp_ember": {"attack": [35.0, 52.0, 35.0], "move": 45.0, "reach": 36.0, "windup": 1.0},
	"spider_black": {"attack": 176.0, "move": 0.0, "reach": 12.0, "windup": 0.0, "range": 176.0, "shot": 200.0, "shot_windup": 0.2},
	"spider_venom": {"attack": 128.0, "move": 26.0, "reach": 64.0, "windup": 0.5, "range": 176.0, "shot": 120.0, "shot_windup": 0.5},
	"beetle_iron": {"attack": 12.0, "move": 18.0, "reach": 12.0, "windup": 0.0},
	"beetle_venom": {"attack": 64.0, "move": 20.0, "reach": 64.0, "windup": 0.3},
	"rat_grey": {"attack": 96.0, "move": 150.0, "reach": 12.0, "windup": 0.0, "rank_speed": [1.0, 1.0, 1.2]},
	"rat_plague": {"attack": 128.0, "move": 60.0, "reach": 12.0, "windup": 0.0, "rank_speed": [1.0, 1.5, 1.6]},
	"grub_pale": {"attack": [128.0, 192.0, 128.0], "move": 60.0, "reach": 12.0, "windup": 0.0, "rank_speed": [1.0, 2.0, 4.5]},
	"grub_rot": {"attack": 128.0, "move": 60.0, "reach": 12.0, "windup": 0.0},
	"snake_venom": {"attack": 48.0, "move": 30.0, "reach": 32.0, "windup": 0.5},
	"snake_void": {"attack": 192.0, "move": 30.0, "reach": 12.0, "windup": 0.0, "range": 192.0, "shot": 110.0, "shot_windup": 0.5},
	"hand_flesh": {"attack": 200.0, "move": 60.0, "reach": 12.0, "windup": 0.0, "rank_speed": [1.0, 1.5, 2.0]},
	"hand_grave": {"attack": 32.0, "move": 0.0, "reach": 32.0, "windup": 0.0},
	"crow_black": {"attack": 96.0, "move": 120.0, "reach": 12.0, "windup": 0.5},
	"crow_plague": {"attack": 12.0, "move": 40.0, "reach": 0.0, "windup": 0.0},
	"skull_ember": {"attack": [128.0, 192.0, 128.0], "move": 0.0, "reach": 12.0, "windup": 0.0, "range": 128.0, "shot": 160.0, "shot_windup": 0.4, "rank_speed": [1.0, 1.5, 1.5]},
	"skull_void": {"attack": 32.0, "move": 20.0, "reach": 32.0, "windup": 0.0},
	"skeleton_bone": {"attack": [24.0, 56.0, 72.0], "move": 42.0, "reach": 24.0, "windup": 0.5},
	"skeleton_cursed": {"attack": 160.0, "move": 42.0, "reach": 12.0, "windup": 0.0, "range": 192.0, "shot": 120.0, "shot_windup": 0.5},
	"bonepile_bone": {"attack": 80.0, "move": 0.0, "reach": 0.0, "windup": 0.0, "range": 64.0, "shot": 100.0, "shot_windup": 0.5},
	"bonepile_grave": {"attack": 160.0, "move": 0.0, "reach": 0.0, "windup": 0.0, "range": 96.0, "shot": 100.0, "shot_windup": 1.0},
	"shade_void": {"attack": 160.0, "move": 24.0, "reach": 0.0, "windup": 0.0, "range": 160.0, "shot": 40.0, "shot_windup": 1.0},
	"shade_blood": {"attack": 128.0, "move": 24.0, "reach": 12.0, "windup": 2.0},
	"mimic_wood": {"attack": 48.0, "move": 0.0, "reach": 48.0, "windup": 0.0},
	"mimic_grave": {"attack": 48.0, "move": 0.0, "reach": 0.0, "windup": 0.0, "range": 48.0, "shot": 100.0, "shot_windup": 0.5},
	"eye_blood": {"attack": 128.0, "move": 30.0, "reach": 0.0, "windup": 0.0},
	"eye_void": {"attack": 320.0, "move": 30.0, "reach": 0.0, "windup": 0.0, "range": 400.0, "shot": 4000.0, "shot_windup": 1.0},
	"eye_venom": {"attack": 96.0, "move": 70.0, "reach": 96.0, "windup": 1.0},
	"fungus_blood": {"attack": 12.0, "move": 0.0, "reach": 12.0, "windup": 0.0},
	"fungus_rot": {"attack": 48.0, "move": 0.0, "reach": 0.0, "windup": 0.0},
	"jelly_frost": {"attack": 12.0, "move": 30.0, "reach": 12.0, "windup": 0.0},
	"jelly_venom": {"attack": 12.0, "move": 30.0, "reach": 12.0, "windup": 0.0},
	"imp_ember": {"attack": 128.0, "move": 70.0, "reach": 12.0, "windup": 0.0, "range": 128.0, "shot": 210.0, "shot_windup": 0.5},
	"imp_void": {"attack": 160.0, "move": 70.0, "reach": 0.0, "windup": 0.0, "range": 160.0, "shot": 100.0, "shot_windup": 0.5},
}
## For a type not in THREATS: a quick one, to be safe.
const UNKNOWN := {"attack": 192.0, "move": 150.0, "reach": 16.0, "windup": 0.0}


## How long `id` of `rank` takes to land a hit on a still cat `d` px away.
static func time_to_hit(id: String, rank: int, d: float) -> float:
	var t: Dictionary = THREATS.get(id, UNKNOWN)
	var scale: float = (t.rank_speed as Array)[rank] if t.has("rank_speed") else Enemy.RANK_SPEED[rank]
	var move: float = t.move * scale
	var best := INF
	if d <= t.reach:
		best = t.windup
	elif move > 0.0:
		best = (d - t.reach) / move + t.windup
	if t.has("range"):
		var shot: float = t.shot * scale
		var approach := 0.0
		if d > t.range:
			approach = (d - t.range) / move if move > 0.0 else INF
		best = minf(best, approach + t.shot_windup + minf(d, t.range) / shot)
	return best


## How far off `id` of `rank` attacks the cat from.
static func attack_distance(id: String, rank: int) -> float:
	var attack: Variant = (THREATS.get(id, UNKNOWN) as Dictionary).attack
	return attack[rank] if attack is Array else attack


## The nearest it may be placed to a cat bed: past its attack distance too.
static func min_bed_distance(id: String, rank: int) -> float:
	return maxf(min_distance(id, rank), attack_distance(id, rank) + 1.0)


## The nearest an enemy `id` of `rank` may be placed to a spawn point.
static func min_distance(id: String, rank: int) -> float:
	var d := MIN_DISTANCE
	while time_to_hit(id, rank, d) < REACT and d < 1000.0:
		d += 2.0
	return d


## Whether the spot of this name is one no enemy may attack from where it's
## placed: a cat bed, a healing beam (HealingBeam1...) or an NPC (NpcPip...).
static func is_haven(spot: String) -> bool:
	return spot == BED or spot.begins_with("HealingBeam") or spot.begins_with("Npc")


## The enemies in `room` placed too near one of its spawn points, healing
## beams or NPCs: [[enemy name, spot's name, distance, the least allowed], ...].
static func violations(room: Node) -> Array:
	var out := []
	var spawns := room.get_node_or_null(^"Spawns")
	var spots: Array[Node] = spawns.get_children() if spawns != null else ([] as Array[Node])
	spots.append_array(room.find_children("*", "HealingBeam", true, false))
	spots.append_array(room.find_children("*", "Npc", true, false))
	for e in room.find_children("*", "BestiaryEnemy", true, false):
		var enemy := e as BestiaryEnemy
		var by_portal := min_distance(enemy.creature_id, enemy.rank)
		var by_bed := min_bed_distance(enemy.creature_id, enemy.rank)
		# The baker puts Spawns and Entities at the room's origin.
		for s in spots:
			var least := by_bed if is_haven(s.name) else by_portal
			var d := (s as Node2D).position.distance_to(enemy.position)
			if d < least:
				out.append([String(enemy.name), String(s.name), roundf(d), least])
	# An ambush's waves (Ambush) keep off beds and the like; they come with the
	# cat already well in, so ways in don't matter.
	for a in room.find_children("*", "Ambush", true, false):
		for foe: Dictionary in (a as Ambush).foes:
			for s in spots:
				var least := min_bed_distance(foe.id, foe.rank)
				var d := (s as Node2D).position.distance_to((a as Ambush).position + foe.at)
				if is_haven(s.name) and d < least:
					out.append(["%s, wave %d" % [foe.id, foe.wave], String(s.name), roundf(d), least])
	return out
