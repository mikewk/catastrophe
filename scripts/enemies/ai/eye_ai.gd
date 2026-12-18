class_name EyeAI
extends EnemyAI
## Eyes float, flying through one-way platforms (walls stop them). Harmless
## to touch.
##
## eye_blood (the watcher): hovers in place, sweeping a searchlight cone (8
## tiles long, 40 degrees wide, blocked by walls) slowly back and forth, drawn
## as a pale wash. A cat in the cone for 0.75 s is spotted: the cone flashes
## red and the eye shrieks for 1 s, the spots where reinforcements will appear
## marked meanwhile (2 to 3 tiles from the cat, or near the eye if there's no
## room there); then 2 reinforcements appear: normal-rank enemies from its
## zone's pool (ZonePools, or its own `reinforcements`). Then it rests 10 s
## with its cone dimmed, and won't call again while they're alive. 2 health.
##
## eye_void (the beam): notices a cat in view anywhere on screen (20 tiles),
## and keeps 5 to 8 tiles from it until a wall comes between them (one-way
## platforms don't). Every 3 s it locks on: a thin violet aiming line to the
## cat for 1 s, fixed in place for the last 0.3 s; then a beam along it for
## 0.6 s (EyeBeam: 1 heart), stopped by walls, not platforms. 3 health.
##
## eye_venom (the sprayer): notices the cat as eye_void does, and keeps 3 to 4
## tiles from it, moving quickly. Every 2 s it locks on: a 30-degree cone, 3
## cat widths long, aimed at the cat for 1 s (fixed for the last 0.3 s), then
## a spray of venom along it: a cat in it is poisoned, half a heart every
## 0.5 s for 3 ticks (a new spray restarts it). 3 health.
##
## Ranks:
## - eye_blood: elite 3 health, a 60-degree cone, 3 reinforcements; ultra 4
##   health (60 degrees, 3), the cone follows the cat for 2 s after spotting
##   it, and it can call again while earlier reinforcements are alive.
## - eye_void: elite 5 health, the beam lasts 1 s and goes through walls;
##   ultra 6 health, the beam sweeps up to 30 degrees toward the cat as it
##   fires, through walls (1 s).
## - eye_venom: elite 4 health, the spray leaves poison puddles on the walls
##   and floors it hits (VenomPuddle, 3 s); ultra 5 health, moves 50% faster
##   (with the puddles).

enum State { WATCH, ALARM, REST, IDLE, KEEP, AIM, FIRE }

const TILE := 16.0
const SOLID := 1

const BLOOD := {
	"health": [2, 3, 4], "reach": 8.0 * TILE, "width": [deg_to_rad(40.0), deg_to_rad(60.0), deg_to_rad(60.0)],
	"sweep": deg_to_rad(60.0), "sweep_time": 6.0,
	"spot": 0.75, "shriek": 1.0, "rest": 10.0,
	"calls": [2, 3, 3], "near_cat": [2.0 * TILE, 3.0 * TILE], "follow": [0.0, 0.0, 2.0],
	"call_while_alive": [false, false, true],
}

const VOID := {
	"health": [3, 5, 6], "notice": 20.0 * TILE, "lose": 1.0,
	"keep": [5.0 * TILE, 8.0 * TILE], "speed": 30.0,
	"every": 3.0, "aim": 1.0, "fixed": 0.3, "beam": [0.6, 1.0, 1.0],
	"through_walls": [false, true, true], "sweep": [0.0, 0.0, deg_to_rad(30.0)], "sweep_rate": deg_to_rad(60.0),
	"reach": 20.0 * TILE,
}

const VENOM := {
	"health": [3, 4, 5], "notice": 20.0 * TILE, "lose": 1.0,
	"keep": [3.0 * TILE, 4.0 * TILE], "speed": [70.0, 70.0, 105.0],
	"every": 2.0, "aim": 1.0, "fixed": 0.3, "spray": 0.35,
	"width": deg_to_rad(30.0), "reach": 96.0,
	"poison_ticks": 3, "poison_every": 0.5, "poison_amount": 0.5,
	"puddles": [false, true, true], "puddle_life": 3.0,
}

const WASH := Color(1.0, 0.97, 0.85, 0.12)
const WASH_RIM := Color(1.0, 0.97, 0.85, 0.25)
const ALARM_RED := Color(1.0, 0.15, 0.12, 0.3)
const AIM_VIOLET := Color(0.75, 0.45, 1.0, 0.75)
const CONE_GREEN := Color(0.4, 0.95, 0.3, 0.18)
const CONE_GREEN_RIM := Color(0.5, 1.0, 0.35, 0.5)
const SPRAY := Color(0.45, 0.9, 0.25)

var kind := "blood"
var state := State.IDLE
var _timer := 0.0
var _cast_in := 0.0
var _unseen := 0.0
var _home := Vector2.ZERO
var _phase := 0.0
var _angle := 0.0
var _swept := 0.0
# eye_blood
var _clock := 0.0
var _spotted := 0.0
var _follow := 0.0
var _spots: Array[Vector2] = []
var _called: Array[BestiaryEnemy] = []
var _cone := PackedVector2Array()
var _hit_cat := false


func setup() -> void:
	super.setup()
	kind = enemy.creature_id.trim_prefix("eye_")
	var r := enemy.rank
	enemy.flying = true
	enemy.collision_mask = SOLID  # walls, not one-way platforms
	enemy.knockback_resistance = 1.0
	enemy.damage_scale = 1.0
	enemy.contact_hitbox.deactivate()  # harmless to touch
	_home = enemy.global_position
	_phase = randf() * TAU
	match kind:
		"blood":
			enemy.max_health = BLOOD.health[r]
			state = State.WATCH
			_clock = randf() * BLOOD.sweep_time
		"void":
			enemy.max_health = VOID.health[r]
		_:
			enemy.max_health = VENOM.health[r]
			speed_scale = VENOM.speed[r] / VENOM.speed[0]
	enemy.health = enemy.max_health


func behave(delta: float) -> void:
	_timer -= delta
	match kind:
		"blood":
			_behave_blood(delta)
		"void":
			_behave_hunter(delta, VOID)
		_:
			_behave_hunter(delta, VENOM)
	queue_redraw()


func animation() -> StringName:
	match state:
		State.ALARM, State.FIRE:
			return &"attack"
		State.KEEP, State.AIM:
			return &"move"
	return &"idle"


func charge() -> float:
	if state == State.AIM:
		var p: Dictionary = VOID if kind == "void" else VENOM
		return clampf(1.0 - _timer / p.aim, 0.0, 1.0)
	if state == State.ALARM:
		return 1.0
	return 0.0


func charge_color() -> Color:
	match kind:
		"blood":
			return Color(1.0, 0.25, 0.2)
		"void":
			return Color(0.7, 0.4, 1.0)
	return Color(0.45, 1.0, 0.35)


func forget_cat() -> void:
	super.forget_cat()
	if kind == "blood":
		if state == State.ALARM:
			state = State.WATCH
		_spotted = 0.0
	elif state in [State.KEEP, State.AIM, State.FIRE]:
		state = State.IDLE
		_home = enemy.global_position


# --- eye_blood ---------------------------------------------------------------------

func _behave_blood(delta: float) -> void:
	var r := enemy.rank
	_hover(delta)
	_called.assign(_called.filter(func(e) -> bool: return is_instance_valid(e) and not e.dead))
	var c := cat()
	# Its cone: sweeping, or (the ultra's, just after spotting) on the cat.
	_follow -= delta
	if _follow > 0.0 and c:
		_angle = (_middle_of(c) - _middle()).angle()
	elif state != State.ALARM:
		_clock += delta * (0.5 if state == State.REST else 1.0)
		_angle = PI / 2.0 + BLOOD.sweep * sin(_clock * TAU / BLOOD.sweep_time)
	_cone = _cone_points(_angle, BLOOD.width[r], BLOOD.reach)
	match state:
		State.WATCH:
			var can_call: bool = BLOOD.call_while_alive[r] or _called.is_empty()
			if can_call and c and Geometry2D.is_point_in_polygon(_middle_of(c), _cone):
				_spotted += delta
				if _spotted >= BLOOD.spot:
					_alarm(c)
			else:
				_spotted = 0.0
		State.ALARM:
			squash = Vector2(1.0 + 0.08 * sin(_timer * 60.0), 1.0 - 0.06 * sin(_timer * 60.0))
			if _timer <= 0.0:
				squash = Vector2.ONE
				_call()
				state = State.REST
				_timer = BLOOD.rest
		State.REST:
			if _timer <= 0.0:
				state = State.WATCH
				_spotted = 0.0


## Spotted: it shrieks, marking where its reinforcements will come.
func _alarm(c: Node2D) -> void:
	state = State.ALARM
	_timer = BLOOD.shriek
	_spotted = 0.0
	_follow = BLOOD.follow[enemy.rank]
	_spots = _find_spots(c, BLOOD.calls[enemy.rank])
	enemy.sprite.attack()


func _call() -> void:
	var pool := ZonePools.pool_for(enemy)
	if pool.is_empty():
		_spots.clear()
		return
	for spot in _spots:
		var id: String = pool[randi() % pool.size()]
		var at := spot
		if BestiaryEnemy.movement_for(id) == BestiaryEnemy.Movement.FLY:
			at.y -= 24.0
		_called.append(BestiaryEnemy.spawn(enemy.get_parent(), id, Enemy.Rank.NORMAL, at))
	_spots.clear()


## Places for `n` reinforcements: on the ground 2 to 3 tiles to either side
## of the cat; failing that, near the eye; failing that, at the eye.
func _find_spots(c: Node2D, n: int) -> Array[Vector2]:
	var spots: Array[Vector2] = []
	var near: Array = BLOOD.near_cat
	for anchor: Vector2 in [c.global_position, enemy.global_position]:
		for dist: float in [near[0], (near[0] + near[1]) / 2.0, near[1]]:
			for side: float in [1.0, -1.0]:
				if spots.size() >= n:
					return spots
				var spot := _ground_at(anchor + Vector2(side * dist, 0.0), anchor == enemy.global_position)
				if spot != Vector2.INF and spots.all(func(s: Vector2) -> bool: return s.distance_to(spot) >= 14.0):
					spots.append(spot)
	while spots.size() < n:
		spots.append(enemy.global_position + Vector2(randf_range(-12.0, 12.0), 0.0))
	return spots


## The ground under (or at) `at`, clear of walls: or INF.
func _ground_at(at: Vector2, far := false) -> Vector2:
	var space := get_world_2d().direct_space_state
	var from := at + Vector2(0.0, -16.0)
	var q := PhysicsPointQueryParameters2D.new()
	q.position = from
	q.collision_mask = SOLID
	if not space.intersect_point(q).is_empty():
		return Vector2.INF  # (in a wall)
	var down := PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, 240.0 if far else 64.0), SOLID | 64)
	var hit := space.intersect_ray(down)
	if hit.is_empty():
		return Vector2.INF
	return hit.position


# --- eye_void and eye_venom ---------------------------------------------------------

func _behave_hunter(delta: float, p: Dictionary) -> void:
	var r := enemy.rank
	var c := cat()
	var sees := c != null and _clear_line(_middle(), _middle_of(c))
	if sees:
		_unseen = 0.0
	else:
		_unseen += delta
	_cast_in -= delta
	match state:
		State.IDLE:
			_hover(delta)
			if sees and _middle().distance_to(_middle_of(c)) <= p.notice:
				state = State.KEEP
				_cast_in = minf(_cast_in, p.every * 0.5)
		State.KEEP:
			if c == null or _unseen > p.lose:
				state = State.IDLE
				_home = enemy.global_position
				return
			_keep_range(c, p)
			if _cast_in <= 0.0 and sees:
				state = State.AIM
				_timer = p.aim
				_cast_in = p.every
				_angle = (_middle_of(c) - _middle()).angle()
		State.AIM:
			# It keeps its distance while it aims, and holds still once its
			# aim's fixed.
			if c and _timer > p.fixed:
				_keep_range(c, p)
				_angle = (_middle_of(c) - _middle()).angle()  # tracks it, then holds
			else:
				enemy.velocity = Vector2.ZERO
			if kind == "venom":
				_cone = _cone_points(_angle, VENOM.width, VENOM.reach)
			if _timer <= 0.0:
				state = State.FIRE
				if kind == "void":
					_fire_beam()
					_timer = VOID.beam[r]
				else:
					_timer = VENOM.spray
					_hit_cat = false
					if VENOM.puddles[r]:
						_splash()
				_swept = 0.0
		State.FIRE:
			enemy.velocity = Vector2.ZERO
			if kind == "void":
				_steer_beam(delta, c)
			else:
				_spray_tick(c)
			if _timer <= 0.0:
				state = State.KEEP if c else State.IDLE


func _keep_range(c: Node2D, p: Dictionary) -> void:
	var to := _middle_of(c) - _middle()
	var d := to.length()
	var speed: float = (p.speed if p.speed is float else p.speed[0]) * speed_scale
	var want := Vector2.ZERO
	if d < p.keep[0]:
		want = -to.normalized() * speed
	elif d > p.keep[1]:
		want = to.normalized() * speed
	enemy.velocity = enemy.velocity.lerp(want, 0.1)
	if absf(to.x) > 1.0:
		enemy.facing = int(signf(to.x))


var _beam: EyeBeam


func _fire_beam() -> void:
	var r := enemy.rank
	_beam = EyeBeam.new()
	_beam.angle = _angle
	_beam.time = VOID.beam[r]
	_beam.reach = VOID.reach
	_beam.through_walls = VOID.through_walls[r]
	enemy.get_parent().add_child(_beam)
	_beam.global_position = _middle()
	enemy.sprite.attack()


## The ultra's beam sweeps toward the cat as it fires (30 degrees at most).
func _steer_beam(delta: float, c: Node2D) -> void:
	if not is_instance_valid(_beam):
		return
	_beam.global_position = _middle()
	var limit: float = VOID.sweep[enemy.rank]
	if limit <= 0.0 or c == null:
		return
	var want := (_middle_of(c) - _middle()).angle()
	var step := clampf(angle_difference(_beam.angle, want), -VOID.sweep_rate * delta, VOID.sweep_rate * delta)
	step = clampf(step, -limit - _swept, limit - _swept)
	_swept += step
	_beam.angle += step
	_angle = _beam.angle


## The spray: a cat in the cone is poisoned (once per spray).
func _spray_tick(c: Node2D) -> void:
	if _hit_cat or c == null:
		return
	if Geometry2D.is_point_in_polygon(_middle_of(c), _cone):
		(c as Player).poison(VENOM.poison_ticks, VENOM.poison_every, VENOM.poison_amount)
		_hit_cat = true


## The elite's spray splashes the walls and floors in its reach.
func _splash() -> void:
	var space := get_world_2d().direct_space_state
	var from := _middle()
	var placed: Array[Vector2] = []
	for i in 5:
		var a := _angle + (float(i) / 4.0 - 0.5) * VENOM.width
		var dir := Vector2.from_angle(a)
		var mask := SOLID | (64 if dir.y > 0.2 else 0)
		var ray := PhysicsRayQueryParameters2D.create(from, from + dir * VENOM.reach, mask)
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or placed.any(func(p: Vector2) -> bool: return p.distance_to(hit.position) < 10.0):
			continue
		placed.append(hit.position)
		var puddle := VenomPuddle.new()
		puddle.life = VENOM.puddle_life
		puddle.normal = hit.normal
		puddle.poison_ticks = VENOM.poison_ticks
		puddle.poison_every = VENOM.poison_every
		puddle.poison_amount = VENOM.poison_amount
		enemy.get_parent().add_child(puddle)
		puddle.global_position = hit.position


# --- Drawing ---------------------------------------------------------------------

func _draw() -> void:
	draw_set_transform_matrix(get_global_transform().affine_inverse())
	match kind:
		"blood":
			if _cone.size() >= 3:
				var wash := WASH
				if state == State.REST or (not BLOOD.call_while_alive[enemy.rank] and not _called.is_empty()):
					wash.a *= 0.4
				if state == State.ALARM:
					wash = ALARM_RED if int(_timer * 10.0) % 2 == 0 else Color(1.0, 0.4, 0.3, 0.18)
				draw_colored_polygon(_cone, wash)
				var rim := WASH_RIM
				rim.a = wash.a * 1.8
				draw_polyline(_cone + PackedVector2Array([_cone[0]]), rim, 1.0)
			for spot in _spots:
				var pulse := 0.5 + 0.5 * sin(GameState.game_time() * 1000.0 / 60.0)
				draw_circle(spot + Vector2(0.0, -6.0), 7.0 + 2.0 * pulse, Color(1.0, 0.15, 0.1, 0.25 + 0.2 * pulse))
				draw_arc(spot + Vector2(0.0, -6.0), 9.0, 0.0, TAU, 16, Color(1.0, 0.3, 0.25, 0.8), 1.0)
		"void":
			if state == State.AIM:
				var reach: float = VOID.reach
				var end := _middle() + Vector2.from_angle(_angle) * reach
				if not VOID.through_walls[enemy.rank]:
					var ray := PhysicsRayQueryParameters2D.create(_middle(), end, SOLID)
					var hit := get_world_2d().direct_space_state.intersect_ray(ray)
					if not hit.is_empty():
						end = hit.position
				var c := AIM_VIOLET
				if _timer <= VOID.fixed:
					c = Color(1.0, 0.85, 1.0, 0.9) if int(_timer * 20.0) % 2 == 0 else AIM_VIOLET
				draw_line(_middle(), end, c, 1.0)
		_:
			if state in [State.AIM, State.FIRE] and _cone.size() >= 3:
				var fill := CONE_GREEN
				var rim := CONE_GREEN_RIM
				if state == State.AIM and _timer <= VENOM.fixed:
					rim = Color(0.85, 1.0, 0.6, 0.85)
				if state == State.FIRE:
					fill.a = 0.32
				draw_colored_polygon(_cone, fill)
				draw_polyline(_cone + PackedVector2Array([_cone[0]]), rim, 1.0)
			if state == State.FIRE:
				# The spray: drops streaming out along the cone.
				var t := 1.0 - _timer / VENOM.spray
				for i in 14:
					var f := fmod(t * 2.0 + i * 0.137, 1.0)
					var a := _angle + (fmod(i * 0.618, 1.0) - 0.5) * VENOM.width
					var at := _middle() + Vector2.from_angle(a) * VENOM.reach * f
					draw_rect(Rect2(at.round() - Vector2(1, 1), Vector2(2, 2)), SPRAY)


# --- Shared ---------------------------------------------------------------------

## A cone from the eye: `width` across, `reach` long, cut short by walls.
func _cone_points(angle: float, width: float, reach: float) -> PackedVector2Array:
	var from := _middle()
	var points := PackedVector2Array([from])
	var space := get_world_2d().direct_space_state
	var rays := 12
	for i in rays + 1:
		var a := angle + (float(i) / rays - 0.5) * width
		var end := from + Vector2.from_angle(a) * reach
		var hit := space.intersect_ray(PhysicsRayQueryParameters2D.create(from, end, SOLID))
		points.append(hit.position if not hit.is_empty() else end)
	return points


func _hover(delta: float) -> void:
	_phase += delta * 2.0
	var want := _home + Vector2(0.0, sin(_phase) * 3.0)
	enemy.velocity = (want - enemy.global_position) * 4.0


## No wall between (one-way platforms don't count).
func _clear_line(a: Vector2, b: Vector2) -> bool:
	return get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(a, b, SOLID)).is_empty()


func _middle() -> Vector2:
	return enemy.global_position + Vector2(0.0, -enemy.art_size.y / 2.0)


func _middle_of(c: Node2D) -> Vector2:
	return c.global_position + Vector2(0.0, -10.0)
