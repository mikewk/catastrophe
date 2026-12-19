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
## The room baker warns when an enemy is too near a spawn point
## (tools/bake_room.gd), and the smoke tests check the test world.

const TILE := 16.0
const REACT := 1.0
const MIN_DISTANCE := 6.0 * TILE

const THREATS := {
	"slime_green": {"move": 50.0, "reach": 64.0, "windup": 0.4},
	"slime_blood": {"move": 70.0, "reach": 96.0, "windup": 0.4},
	"slime_void": {"move": 60.0, "reach": 16.0, "windup": 0.5},
	"ooze_rot": {"move": 18.0, "reach": 12.0, "windup": 0.0},
	"ooze_brine": {"move": 22.0, "reach": 12.0, "windup": 0.0, "range": 120.0, "shot": 120.0, "shot_windup": 1.5},
	"cube_gel": {"move": 18.0, "reach": 32.0, "windup": 1.5},
	"bat_brown": {"move": 40.0, "reach": 12.0, "windup": 0.0, "range": 112.0, "shot": 210.0, "shot_windup": 1.0},
	"bat_void": {"move": 48.0, "reach": 12.0, "windup": 0.0, "range": 144.0, "shot": 170.0, "shot_windup": 1.5},
	"ghost_pale": {"move": 42.0, "reach": 12.0, "windup": 0.0},
	"ghost_void": {"move": 22.0, "reach": 64.0, "windup": 2.0},
	"wisp_arcane": {"move": 30.0, "reach": 12.0, "windup": 0.0, "range": 160.0, "shot": 45.0, "shot_windup": 1.0},
	"wisp_ember": {"move": 45.0, "reach": 36.0, "windup": 1.0},
	"spider_black": {"move": 0.0, "reach": 12.0, "windup": 0.0, "range": 176.0, "shot": 200.0, "shot_windup": 0.2},
	"spider_venom": {"move": 26.0, "reach": 64.0, "windup": 0.5, "range": 176.0, "shot": 120.0, "shot_windup": 0.5},
	"beetle_iron": {"move": 18.0, "reach": 12.0, "windup": 0.0},
	"beetle_venom": {"move": 20.0, "reach": 64.0, "windup": 0.3},
	"rat_grey": {"move": 150.0, "reach": 12.0, "windup": 0.0, "rank_speed": [1.0, 1.0, 1.2]},
	"rat_plague": {"move": 60.0, "reach": 12.0, "windup": 0.0, "rank_speed": [1.0, 1.5, 1.6]},
	"grub_pale": {"move": 60.0, "reach": 12.0, "windup": 0.0, "rank_speed": [1.0, 2.0, 4.5]},
	"grub_rot": {"move": 60.0, "reach": 12.0, "windup": 0.0},
	"snake_venom": {"move": 30.0, "reach": 32.0, "windup": 0.5},
	"snake_void": {"move": 30.0, "reach": 12.0, "windup": 0.0, "range": 192.0, "shot": 110.0, "shot_windup": 0.5},
	"hand_flesh": {"move": 60.0, "reach": 12.0, "windup": 0.0, "rank_speed": [1.0, 1.5, 2.0]},
	"hand_grave": {"move": 0.0, "reach": 32.0, "windup": 0.0},
	"crow_black": {"move": 120.0, "reach": 12.0, "windup": 0.5},
	"crow_plague": {"move": 40.0, "reach": 0.0, "windup": 0.0},
	"skull_ember": {"move": 0.0, "reach": 12.0, "windup": 0.0, "range": 128.0, "shot": 160.0, "shot_windup": 0.4, "rank_speed": [1.0, 1.5, 1.5]},
	"skull_void": {"move": 20.0, "reach": 32.0, "windup": 0.0},
	"skeleton_bone": {"move": 42.0, "reach": 24.0, "windup": 0.5},
	"skeleton_cursed": {"move": 42.0, "reach": 12.0, "windup": 0.0, "range": 192.0, "shot": 120.0, "shot_windup": 0.5},
	"bonepile_bone": {"move": 0.0, "reach": 0.0, "windup": 0.0, "range": 64.0, "shot": 100.0, "shot_windup": 0.5},
	"bonepile_grave": {"move": 0.0, "reach": 0.0, "windup": 0.0, "range": 96.0, "shot": 100.0, "shot_windup": 1.0},
	"shade_void": {"move": 24.0, "reach": 0.0, "windup": 0.0, "range": 160.0, "shot": 40.0, "shot_windup": 1.0},
	"shade_blood": {"move": 24.0, "reach": 12.0, "windup": 2.0},
	"mimic_wood": {"move": 0.0, "reach": 48.0, "windup": 0.0},
	"mimic_grave": {"move": 0.0, "reach": 0.0, "windup": 0.0, "range": 48.0, "shot": 100.0, "shot_windup": 0.5},
	"eye_blood": {"move": 30.0, "reach": 0.0, "windup": 0.0},
	"eye_void": {"move": 30.0, "reach": 0.0, "windup": 0.0, "range": 400.0, "shot": 4000.0, "shot_windup": 1.0},
	"eye_venom": {"move": 70.0, "reach": 96.0, "windup": 1.0},
	"fungus_blood": {"move": 0.0, "reach": 12.0, "windup": 0.0},
	"fungus_rot": {"move": 0.0, "reach": 0.0, "windup": 0.0},
	"jelly_frost": {"move": 30.0, "reach": 12.0, "windup": 0.0},
	"jelly_venom": {"move": 30.0, "reach": 12.0, "windup": 0.0},
	"imp_ember": {"move": 70.0, "reach": 12.0, "windup": 0.0, "range": 128.0, "shot": 210.0, "shot_windup": 0.5},
	"imp_void": {"move": 70.0, "reach": 0.0, "windup": 0.0, "range": 160.0, "shot": 100.0, "shot_windup": 0.5},
}
## For a type not in THREATS: a quick one, to be safe.
const UNKNOWN := {"move": 150.0, "reach": 16.0, "windup": 0.0}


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


## The nearest an enemy `id` of `rank` may be placed to a spawn point.
static func min_distance(id: String, rank: int) -> float:
	var d := MIN_DISTANCE
	while time_to_hit(id, rank, d) < REACT and d < 1000.0:
		d += 2.0
	return d


## The enemies in `room` placed too near one of its spawn points:
## [[enemy name, spawn name, distance, the least allowed], ...].
static func violations(room: Node) -> Array:
	var out := []
	var spawns := room.get_node_or_null(^"Spawns")
	if spawns == null:
		return out
	for e in room.find_children("*", "BestiaryEnemy", true, false):
		var enemy := e as BestiaryEnemy
		var least := min_distance(enemy.creature_id, enemy.rank)
		# The baker puts Spawns and Entities at the room's origin.
		for s in spawns.get_children():
			var d := (s as Node2D).position.distance_to(enemy.position)
			if d < least:
				out.append([String(enemy.name), String(s.name), roundf(d), least])
	return out
