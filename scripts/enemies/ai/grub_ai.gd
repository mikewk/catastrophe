class_name GrubAI
extends EnemyAI
## Grubs crawl slowly along any surface, round corners and up walls and
## across ceilings, turning back rather than crawl into hazards. One that
## sees the cat ahead of it (facing it, in view, within 8 tiles) speeds up to
## three times its base pace, dropping back once the cat isn't ahead of it,
## in view and near enough.
##
## grub_pale (the roller): half a heart on touch. 3 health.
##
## grub_rot (the spiny one): every few seconds it leaves a cat-sized puddle
## of rot on the surface it's on (4 s; it slows the cat and stings half a
## heart a second). Dying, it leaves a trap puddle on the floor below that
## grows to twice the size over 2 s and lasts 2 s more: it slows the cat,
## which can't jump out of it. 2 health.
##
## Ranks:
## - grub_pale: elite 6 health, sees 50% further, rushes at 6x; ultra 8
##   health, 50% faster, rushes at 9x, 1 heart on touch.
## - grub_rot: elite 4 health, its death puddle grows in 1 s, lasts 5 s in
##   all and stings; ultra 6 health, grows in 0.5 s, lasts 6 s and stings.

const SIGHT_MASK := 1 | 2
const SOLID_ONLY := 1
const AHEAD := 6.0

const PALE := {
	"health": [3, 6, 8], "speed": [1.0, 1.0, 1.5], "touch": [0.5, 0.5, 1.0],
	"sight": [128.0, 192.0, 128.0],
	# Its rush, as a multiple of the base crawl (not of its rank's speed).
	"rush": [3.0, 6.0, 9.0],
}

const ROT := {
	"health": [2, 4, 6], "speed": [1.0, 1.0, 1.0], "touch": [0.5, 0.5, 0.5],
	"sight": [128.0, 128.0, 128.0], "rush": [3.0, 3.0, 3.0],
	# Puddles: how often, how big, how long, the sting.
	"puddle_every": [2.5, 3.5], "puddle_width": 32.0, "puddle_life": 4.0,
	"puddle_sting": 0.5, "puddle_sting_every": 1.0,
	# Its death puddle: grows to twice the size over grow_time, and lasts
	# trap_life in all, by rank.
	"grow_time": [2.0, 1.0, 0.5], "trap_life": [4.0, 5.0, 6.0],
	# Elite and ultra trap puddles sting too (half a heart a second).
	"trap_sting": [0.0, 0.5, 0.5],
}

## Its crawl (the rush is a multiple of this, by type and rank).
const CRAWL := 12.0
## It must be heading this much toward the cat to count as facing it.
const FACING := 0.5
## Drops the rush with the cat this much further off than it notices it.
const LOSE := 1.15

var is_rot := false
var rushing := false
var _p: Dictionary
var _n := Vector2.UP
var _d := Vector2.RIGHT
var _feet := Vector2.ZERO
var _started := false
var _puddle_cd := 0.0


func setup() -> void:
	super.setup()
	is_rot = enemy.creature_id == "grub_rot"
	_p = ROT if is_rot else PALE
	var r := enemy.rank
	enemy.max_health = _p.health[r]
	enemy.health = enemy.max_health
	speed_scale = _p.speed[r]
	enemy.damage_scale = 1.0
	enemy.contact_hitbox.heart_damage = _p.touch[r]
	enemy.knockback_resistance = 1.0  # it clings on
	enemy.flying = true
	enemy.collision_mask = 0  # it moves itself along the surface
	_d = Vector2(float(enemy.facing), 0.0)
	if is_rot:
		_puddle_cd = randf_range(ROT.puddle_every[0], ROT.puddle_every[1])
		enemy.defeated.connect(_leave_trap)


func behave(delta: float) -> void:
	if not _started:
		# Where it is once it's been placed.
		_started = true
		_feet = enemy.global_position
		_n = Vector2.UP
	enemy.velocity = Vector2.ZERO
	_update_rush()
	_crawl(CRAWL * (_p.rush[enemy.rank] if rushing else speed_scale) * delta)
	if is_rot:
		_puddle_cd -= delta
		if _puddle_cd <= 0.0:
			_puddle_cd = randf_range(ROT.puddle_every[0], ROT.puddle_every[1])
			_leave_puddle()
	enemy.global_position = _feet
	enemy.rotation = rotate_toward(enemy.rotation, Vector2.UP.angle_to(_n), 14.0 * delta)
	if enemy.health_bar:
		enemy.health_bar.rotation = -enemy.rotation


func animation() -> StringName:
	return &"move"


func forget_cat() -> void:
	rushing = false


## Rushes at a cat that's ahead of it, in view and near enough.
func _update_rush() -> void:
	var c := cat() as Node2D
	if c == null:
		rushing = false
		return
	var to := c.global_position + Vector2(0.0, -10.0) - _body()
	var sight: float = _p.sight[enemy.rank]
	var reach := sight * (LOSE if rushing else 1.0)
	# Ahead of it (the way it's heading), in view, and near enough: it
	# rushes, and stops as soon as any of those isn't so.
	rushing = to.length() <= reach and _d.dot(to.normalized()) >= FACING and _sees(c)


# --- Crawling ---------------------------------------------------------------------

func _crawl(distance: float) -> void:
	var left := distance
	while left > 0.0:
		var step := minf(left, 2.0)
		left -= step
		# Inner corner: a wall (or ceiling, or floor) ahead. Climb onto it.
		if _solid(_feet + _d * AHEAD + _n * 3.0):
			_feet = OozeAI._snap_to_face(_feet, _d)
			var old_n := _n
			_n = -_d
			_d = old_n
			_feet += _d * 1.0
			continue
		if _hazard_near(_feet + _d * 10.0 - _n * 4.0) or _hazard_near(_feet + _d * 10.0 + _n * 8.0):
			_d = -_d
			rushing = false
		_feet += _d * step
		# Outer corner: nothing under it any more. Go round the edge.
		if not _solid(_feet - _n * 2.0):
			_feet = OozeAI._snap_to_edge(_feet, _d)
			var old_d := _d
			_d = -_n
			_n = old_d
			_feet += _d * 1.0
	enemy.facing = 1 if _d.dot(Vector2.RIGHT.rotated(Vector2.UP.angle_to(_n))) > 0.0 else -1


# --- grub_rot's puddles ---------------------------------------------------------------------

func _leave_puddle() -> void:
	var puddle := RotPuddle.new()
	puddle.normal = _n
	puddle.width = ROT.puddle_width
	puddle.life = ROT.puddle_life
	puddle.sting = ROT.puddle_sting
	puddle.sting_every = ROT.puddle_sting_every
	enemy.get_parent().add_child(puddle)
	puddle.global_position = _feet
	puddle.add_to_group(&"rot_puddles")


## Dying: a trap puddle on the floor below it, growing to twice the size.
func _leave_trap() -> void:
	var from := _body()
	var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, 400.0), SOLID_ONLY | 64)
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var puddle := RotPuddle.new()
	puddle.trap = true
	puddle.normal = Vector2.UP
	puddle.width = ROT.puddle_width
	puddle.grow_to = ROT.puddle_width * 2.0
	puddle.grow_time = ROT.grow_time[enemy.rank]
	puddle.life = ROT.trap_life[enemy.rank]
	puddle.sting = ROT.trap_sting[enemy.rank]
	puddle.sting_every = ROT.puddle_sting_every
	enemy.get_parent().add_child.call_deferred(puddle)
	puddle.position = enemy.get_parent().to_local(hit.position)
	puddle.add_to_group(&"rot_puddles")


# --- Shared ---------------------------------------------------------------------

func _sees(c: Node2D) -> bool:
	var ray := PhysicsRayQueryParameters2D.create(_body(), c.global_position + Vector2(0.0, -10.0), SIGHT_MASK)
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()


## The middle of its body, off the surface it's on.
func _body() -> Vector2:
	return _feet + _n * (enemy.art_size.y / 2.0)


func _solid(point: Vector2) -> bool:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = point
	query.collision_mask = SOLID_ONLY
	return not get_world_2d().direct_space_state.intersect_point(query, 1).is_empty()


func _hazard_near(point: Vector2) -> bool:
	for hazard in get_tree().get_nodes_in_group(&"hazards"):
		if (hazard as Node2D).global_position.distance_squared_to(point) < 100.0:
			return true
	return false
