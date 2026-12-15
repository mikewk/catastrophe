class_name BeetleAI
extends EnemyAI
## Beetles crawl on the wallpaper (drawn top-down, as they are), only where
## it shows: not behind ground or platforms, nor across windows and holes.
## They turn to face the way they go, and pass behind the cat.
##
## beetle_iron (the tank): crawls slowly along a set path, there and back or
## round and round (`path` lines in the room's decor file; with none it
## paces a few tiles either side of where it started). It can't be hurt, so
## a downward scratch pogos off it (puzzles). Touching it is like a hazard:
## half a heart and back to safe ground.
##
## beetle_venom (the sprayer): potters about near home until the cat comes
## within 20 tiles, then crawls closer. Within about 4 tiles it turns its
## back on the cat and sprays a cloud of venom gas at it that lingers 2 s
## and poisons like a spider_venom's bite. 3 health.
##
## Ranks: beetle_iron elite moves 75% faster, ultra 150% faster.
## beetle_venom elite: the cloud lingers 4 s, sprays every 2 s (not 3);
## ultra moves twice as fast, the cloud lingers 4 s, sprays every 1 s.
## Health x1/x2/x3 by default.

enum State { WANDER, PAUSE, PATH, APPROACH, TURN, SPRAY }

## Wallpaper's z: beetles sit just in front of it, behind everything else.
const Z := -2

const IRON := {
	"speed": 20.0, "rank_speed": [1.0, 1.75, 2.5],
	# Without a set path: paces this far either side of where it started.
	"pace": 48.0,
	# A path counts as its own if the path's first point is this close.
	"claim": 128.0,
	"touch": 0.5,
}

const VENOM := {
	"health": 3, "speed": 18.0, "rank_speed": [1.0, 1.0, 2.0],
	# Pottering near home: how far, and the pauses.
	"wander": 40.0, "pause": [0.5, 1.5],
	# Notices the cat within 20 tiles; crawls in to `near`.
	"notice": 320.0, "near": 40.0,
	# The spray: from this close, turning its back first; how often.
	"spray_range": 64.0, "turn": 0.35, "spray_every": [3.0, 2.0, 1.0], "first_spray": 0.5,
	"cloud_life": [2.0, 4.0, 4.0], "cloud_radius": 18.0, "cloud_speed": 70.0,
}

var state := State.WANDER
var is_iron := false
var _map: WallMap
var _center := Vector2.ZERO
var _radius := 8.0
var _heading := Vector2.UP
var _timer := 0.0
var _cd := 0.0
var _target := Vector2.ZERO
var _home := Vector2.ZERO
var _started := false
# beetle_iron's path.
var _points := PackedVector2Array()
var _loop := false
var _index := 0
var _step := 1


func setup() -> void:
	super.setup()
	is_iron = enemy.creature_id == "beetle_iron"
	enemy.flying = true
	enemy.collision_mask = 0  # it's on the wall, not in the world
	enemy.knockback_resistance = 1.0
	enemy.z_index = Z
	enemy.facing = 1
	_radius = minf(enemy.art_size.x, enemy.art_size.y) * 0.35
	if is_iron:
		speed_scale = IRON.rank_speed[enemy.rank]
		enemy.immune = true
		enemy.contact_hitbox.is_hazard = true
		enemy.contact_hitbox.heart_damage = IRON.touch
		enemy.blocked.connect(_clang)
	else:
		enemy.max_health = VENOM.health * [1, 2, 3][enemy.rank]
		enemy.health = enemy.max_health
		speed_scale = VENOM.rank_speed[enemy.rank]
		_cd = VENOM.first_spray


func behave(delta: float) -> void:
	if not _started:
		_start()
	_timer -= delta
	_cd -= delta
	enemy.velocity = Vector2.ZERO
	if is_iron:
		_follow_path(delta)
	else:
		_behave_venom(delta)
	_place(delta)
	if enemy.health_bar:
		enemy.health_bar.rotation = 0.0


func animation() -> StringName:
	return &"idle" if state in [State.PAUSE, State.TURN] else &"move"


func charge() -> float:
	if state == State.TURN:
		return clampf(1.0 - _timer / VENOM.turn, 0.0, 1.0)
	return 0.0


func charge_color() -> Color:
	return Color(0.6, 1.0, 0.35)


## The first frame: where it is now, and (beetle_iron) its path.
func _start() -> void:
	_started = true
	_map = WallMap.of(enemy)
	_center = _middle_of(enemy.global_position)
	_home = _center
	if is_iron:
		_pick_path()
		state = State.PATH
	else:
		state = State.PAUSE
		_timer = randf_range(VENOM.pause[0], VENOM.pause[1])


# --- Moving on the wall ------------------------------------------------------------

## Crawls toward `to` at `speed`, sliding along the edges of the wallpaper.
## False if it can't move at all.
func _crawl_to(to: Vector2, speed: float, delta: float) -> bool:
	var d := to - _center
	if d.length() < 0.5:
		return true
	var step := d.limit_length(speed * delta)
	# Somewhere it shouldn't be (placed overlapping a shelf, say): any move
	# goes, so it can crawl clear.
	var stuck := not _map.fits(_center, _radius)
	for tryit: Vector2 in [step, Vector2(step.x, 0.0), Vector2(0.0, step.y)]:
		if tryit.length() < 0.01:
			continue
		if stuck or _map.fits(_center + tryit, _radius):
			_center += tryit
			_heading = _heading.slerp(tryit.normalized(), 0.3).normalized()
			return true
	return false


## The enemy's feet sit below its middle (the art is drawn up from the feet);
## the sprite turns to face its heading.
func _place(delta: float) -> void:
	enemy.global_position = _center + Vector2(0.0, enemy.art_size.y / 2.0)
	var want := _heading.angle() + PI / 2.0
	enemy.sprite.rotation = lerp_angle(enemy.sprite.rotation, want, 1.0 - exp(-12.0 * delta))


func _middle_of(feet: Vector2) -> Vector2:
	return feet - Vector2(0.0, enemy.art_size.y / 2.0)


# --- beetle_iron ---------------------------------------------------------------------

func _pick_path() -> void:
	var best: BeetlePath = null
	var best_d: float = IRON.claim
	for p in get_tree().get_nodes_in_group(&"beetle_paths"):
		var path := p as BeetlePath
		if path.points.size() < 2:
			continue
		var d := path.points[0].distance_to(_center)
		if d < best_d:
			best = path
			best_d = d
	if best:
		_points = best.points
		_loop = best.loop
		_index = 0
		_step = 1
		return
	# No set path: pace either side of here, as far as the wallpaper allows.
	var left := _center
	var right := _center
	var reach: float = IRON.pace
	for i in int(reach / 2.0):
		if _map.fits(left - Vector2(2.0, 0.0), _radius):
			left.x -= 2.0
		if _map.fits(right + Vector2(2.0, 0.0), _radius):
			right.x += 2.0
	_points = PackedVector2Array([left, right])
	_loop = false
	_index = 1
	_step = 1


func _follow_path(delta: float) -> void:
	if _points.size() < 2:
		return
	var target := _points[_index]
	var moved := _crawl_to(target, IRON.speed * speed_scale, delta)
	if _center.distance_to(target) < 0.75 or not moved:
		if _loop:
			_index = (_index + 1) % _points.size()
		else:
			if _index + _step < 0 or _index + _step >= _points.size():
				_step = -_step
			_index += _step


## A hit on its shell: a clang of sparks, and no damage.
func _clang(hitbox: Hitbox) -> void:
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.emitting = true
	p.amount = 8
	p.lifetime = 0.25
	p.explosiveness = 1.0
	p.direction = (hitbox.global_position - _center).normalized()
	p.spread = 70.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 50.0
	p.initial_velocity_max = 110.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.0
	p.color = Color(1.0, 0.95, 0.7)
	p.z_index = 3
	enemy.get_parent().add_child(p)
	p.global_position = _center.lerp(hitbox.global_position, 0.5)
	get_tree().create_timer(0.5).timeout.connect(p.queue_free)
	squash = Vector2(1.15, 0.9)


# --- beetle_venom ---------------------------------------------------------------------

func _behave_venom(delta: float) -> void:
	var c := cat() as Node2D
	var to_cat := Vector2.ZERO
	var dist := INF
	if c:
		to_cat = c.global_position + Vector2(0.0, -12.0) - _center
		dist = to_cat.length()
	var engaged := dist <= VENOM.notice
	var speed: float = VENOM.speed * speed_scale
	match state:
		State.PAUSE:
			if engaged:
				state = State.APPROACH
			elif _timer <= 0.0:
				_pick_wander()
		State.WANDER:
			if engaged:
				state = State.APPROACH
			elif not _crawl_to(_target, speed, delta) or _center.distance_to(_target) < 1.0:
				state = State.PAUSE
				_timer = randf_range(VENOM.pause[0], VENOM.pause[1])
		State.APPROACH:
			if not engaged:
				_home = _center  # potters about where it lost the cat
				state = State.PAUSE
				_timer = 0.5
				return
			if dist > VENOM.near:
				_crawl_to(_center + to_cat.normalized() * (dist - VENOM.near), speed, delta)
			if _cd <= 0.0 and dist <= VENOM.spray_range:
				state = State.TURN
				_timer = VENOM.turn
		State.TURN:
			# Turns its back on the cat.
			if c:
				_heading = _heading.slerp(-to_cat.normalized(), 1.0 - exp(-14.0 * delta)).normalized()
			if _timer <= 0.0:
				_spray(to_cat.normalized() if c else -_heading)
				state = State.SPRAY
				_timer = 0.4
		State.SPRAY:
			squash = Vector2(1.1, 0.9)
			if _timer <= 0.0:
				state = State.APPROACH
				_cd = VENOM.spray_every[enemy.rank]


func forget_cat() -> void:
	if not is_iron and state in [State.APPROACH, State.TURN, State.SPRAY]:
		_home = _center  # potters about where it is
		state = State.PAUSE
		_timer = 0.5


func _pick_wander() -> void:
	for i in 8:
		# About home, never lower than it (it starts just above the floor).
		var spot := _home + Vector2(randf_range(-VENOM.wander, VENOM.wander), randf_range(-VENOM.wander * 0.6, 0.0))
		if _map.fits(spot, _radius):
			_target = spot
			state = State.WANDER
			return
	_timer = 0.5


func _spray(dir: Vector2) -> void:
	enemy.sprite.attack()
	var cloud := VenomCloud.new()
	cloud.life = VENOM.cloud_life[enemy.rank]
	cloud.radius = VENOM.cloud_radius
	cloud.velocity = dir * VENOM.cloud_speed
	enemy.get_parent().add_child(cloud)
	# From its rear, which faces the cat.
	cloud.global_position = _center + dir * (_radius + 6.0)
