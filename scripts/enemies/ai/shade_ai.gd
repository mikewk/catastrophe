class_name ShadeAI
extends EnemyAI
## Shades float and pass through terrain.
##
## shade_void (the hexer): drifts slowly, keeping about 6 tiles from the cat.
## Every 4 s, with the cat in view within 10 tiles, it winds up for 1 s
## (violet aura) and throws a slow, gently homing curse bolt that passes
## through terrain (`CurseBolt`): no damage, but left and right swap for 2 s
## (every left / right input). A cat already cursed shrugs it off. A scratch
## pops the bolt. Harmless to touch. 3 health.
##
## shade_blood (the echo): once it spots the cat (within 8 tiles, in view) it
## follows the cat's exact path 2 s behind, replaying its moves, a red tether
## showing the whole path between them; if the cat stands still it closes the
## gap at 1.5x speed. 1 heart on touch, after which it drops back to 2 s
## behind. A hit makes it lose the trail for 1 s (then it catches back up at
## its closing speed). It never gives up (only the cat dying ends it). 3
## health.
##
## Ranks:
## - shade_void: elite 4 health, the curse lasts 3 s, bolts 50% faster; ultra
##   6 health, two bolts at a time in a spread (3 s, 50% faster), and the
##   curse also swaps up and down for scratching and climbing.
## - shade_blood: elite 4 health, 1.5 s behind, closing at 1.75x, leaving
##   short-lived blood puddles on the ground under its path (`BloodDrop`,
##   half a heart); ultra can't be killed but can be
##   pogoed (a hit still loses it the trail), closes the gap at 2x speed
##   (1.5 s behind, with the blood puddles).

enum State { IDLE, KEEP_AWAY, WIND_UP, FOLLOW }

const TILE := 16.0

const VOID := {
	"health": [3, 4, 6], "speed": 24.0,
	"sight": 10.0 * TILE, "keep": 6.0 * TILE, "memory": 4.0,
	"every": 4.0, "wind_up": 1.0,
	"bolt_speed": [40.0, 60.0, 60.0], "curse": [2.0, 3.0, 3.0], "vertical": [false, false, true],
	"bolts": [1, 1, 2], "spread": deg_to_rad(28.0), "life": 5.0,
}

const BLOOD := {
	"health": [3, 4, 6], "immune": [false, false, true],
	"sight": 8.0 * TILE,
	"behind": [2.0, 1.5, 1.5], "close": [1.5, 1.75, 2.0],
	# The cat counts as standing still having moved less than `still` px in
	# the last `still_time` s.
	"still": 2.0, "still_time": 0.25, "lose": 1.0,
	# Its blood trail: a drop drips from it every `trail_every` px it goes,
	# falling to the ground below (up to `trail_drop` px down) to leave a
	# puddle lasting `trail_life` s.
	"trail": [false, true, true], "trail_every": 10.0, "trail_life": 1.2, "trail_drop": 160.0,
	# How quickly it eases into and out of its closing speed (a spring's
	# stiffness: about 0.6 s to settle).
	"ease": 7.0,
}


var state := State.IDLE
var is_blood := false
var _timer := 0.0
var _cast_in := 0.0
var _unseen := 99.0
var _home := Vector2.ZERO
var _phase := 0.0
# shade_blood's trail: the cat's positions over time (x, y, time).
var _path: Array[Vector3] = []
var _clock := 0.0
var _play := 0.0
var _freeze := 0.0
var _dropping_back := false
var _trail_left := 0.0
var _rate := 1.0
var _tether: Line2D
var _last_puddle := Vector2(INF, INF)
var _rate_vel := 0.0


func setup() -> void:
	super.setup()
	is_blood = enemy.creature_id == "shade_blood"
	var r := enemy.rank
	enemy.flying = true
	enemy.collision_mask = 0  # through terrain
	enemy.knockback_resistance = 1.0
	enemy.damage_scale = 1.0
	_home = enemy.global_position
	_phase = randf() * TAU
	if is_blood:
		enemy.max_health = BLOOD.health[r]
		enemy.immune = BLOOD.immune[r]
		enemy.contact_hitbox.damage = 1
		enemy.contact_hitbox.heart_damage = 0.0
		enemy.contact_hitbox.hit_landed.connect(func(_t: Node) -> void:
			if state == State.FOLLOW:
				_dropping_back = true)
		enemy.blocked.connect(func(h: Hitbox) -> void:
			if is_cat_attack(h):
				_lose_trail())
		enemy.defeated.connect(func() -> void:
			if _tether:
				_tether.visible = false)
	else:
		enemy.max_health = VOID.health[r]
		enemy.contact_hitbox.deactivate()  # its bolts are its attack
		_cast_in = VOID.every * 0.5
	enemy.health = enemy.max_health


func behave(delta: float) -> void:
	_timer -= delta
	if is_blood:
		_behave_blood(delta)
	else:
		_behave_void(delta)


## The tether's rebuilt every frame drawn (not every physics step), from
## where the shade and the cat are right then, so its ends never trail them.
func _process(_delta: float) -> void:
	_update_tether()


func animation() -> StringName:
	match state:
		State.WIND_UP:
			return &"attack"
		State.KEEP_AWAY, State.FOLLOW:
			return &"move"
	return &"idle"


func charge() -> float:
	if state == State.WIND_UP:
		return clampf(1.0 - _timer / VOID.wind_up, 0.0, 1.0)
	return 0.0


func charge_color() -> Color:
	return Color(0.65, 0.35, 1.0)


func on_hit(hitbox: Hitbox) -> void:
	if is_blood and is_cat_attack(hitbox):
		_lose_trail()


func forget_cat() -> void:
	super.forget_cat()
	_unseen = 99.0
	_path.clear()
	state = State.IDLE
	_home = enemy.global_position


# --- shade_void ---------------------------------------------------------------------

func _behave_void(delta: float) -> void:
	var c := cat()
	var sees := c != null and c.global_position.distance_to(enemy.global_position) <= VOID.sight and _in_view(c)
	if sees:
		_unseen = 0.0
	else:
		_unseen += delta
	match state:
		State.IDLE:
			_bob(delta)
			if sees:
				state = State.KEEP_AWAY
		State.KEEP_AWAY:
			if c == null or _unseen > VOID.memory:
				state = State.IDLE
				_home = enemy.global_position
				return
			_keep_away(c)
			_cast_in -= delta
			if _cast_in <= 0.0 and sees:
				state = State.WIND_UP
				_timer = VOID.wind_up
		State.WIND_UP:
			enemy.velocity = enemy.velocity.move_toward(Vector2.ZERO, 120.0 * delta)
			if c:
				_face(c.global_position.x - enemy.global_position.x)
			squash = Vector2(1.0 + 0.04 * sin(_timer * 30.0), 1.0)
			if _timer <= 0.0:
				squash = Vector2.ONE
				if c:
					_throw(c)
				state = State.KEEP_AWAY
				_cast_in = VOID.every - VOID.wind_up  # every 4 s, wind-up included


## Drifts toward the spot about 6 tiles from the cat, on its side of it.
func _keep_away(c: Node2D) -> void:
	var from_cat := enemy.global_position - c.global_position
	if from_cat.length() < 1.0:
		from_cat = Vector2(float(-enemy.facing), 0.0)
	var spot := c.global_position + from_cat.normalized() * VOID.keep
	var to := spot - enemy.global_position
	var want := to.normalized() * VOID.speed if to.length() > 4.0 else Vector2.ZERO
	enemy.velocity = enemy.velocity.lerp(want, 0.08)
	_face(c.global_position.x - enemy.global_position.x)


func _throw(c: Node2D) -> void:
	var r := enemy.rank
	var from := _middle()
	var at := (c.global_position + Vector2(0.0, -12.0) - from).angle()
	var n: int = VOID.bolts[r]
	for i in n:
		var bolt := CurseBolt.new()
		bolt.speed = VOID.bolt_speed[r]
		bolt.curse_time = VOID.curse[r]
		bolt.vertical = VOID.vertical[r]
		bolt.life = VOID.life
		bolt.target = c
		var off := (float(i) - float(n - 1) / 2.0) * VOID.spread
		bolt.velocity = Vector2.from_angle(at + off) * bolt.speed
		enemy.get_parent().add_child(bolt)
		bolt.global_position = from


# --- shade_blood ---------------------------------------------------------------------

func _behave_blood(delta: float) -> void:
	var r := enemy.rank
	var c := cat()
	match state:
		State.IDLE:
			_bob(delta)
			if c and c.global_position.distance_to(enemy.global_position) <= BLOOD.sight and _in_view(c):
				_start_trail(c)
		State.FOLLOW:
			if c == null:
				forget_cat()
				return
			_clock += delta
			_path.append(Vector3(c.global_position.x, c.global_position.y, _clock))
			var behind: float = BLOOD.behind[r]
			var lag := _clock - _play
			if _dropping_back and lag >= behind:
				_dropping_back = false
			_freeze -= delta
			# Its replay speed: stopped dead (losing the trail, dropping back),
			# or easing in and out of its closing speed (a critically damped
			# spring: no jolt either way, no overshoot).
			var close: float = BLOOD.close[r]
			var rate := 1.0
			if _cat_still():
				rate = close
			elif lag > behind:
				# Catching back up, slowing as it nears its usual delay.
				rate = lerpf(1.0, close, clampf((lag - behind) / 0.4, 0.0, 1.0))
			if _freeze > 0.0 or _dropping_back:
				_rate = 0.0
				_rate_vel = 0.0
			else:
				var w: float = BLOOD.ease
				_rate_vel += (w * w * (rate - _rate) - 2.0 * w * _rate_vel) * delta
				_rate += _rate_vel * delta
			_play = minf(_play + delta * maxf(_rate, 0.0), _clock)
			_trim()
			var was := enemy.global_position
			var at := _at(_play)
			enemy.velocity = (at - was) / delta if delta > 0.0 else Vector2.ZERO
			_face(enemy.velocity.x)
			if BLOOD.trail[r]:
				_bleed(was.distance_to(at))


## On the cat's trail: first straight from where it is to where it saw the
## cat (taking its usual delay), then along the cat's path.
func _start_trail(c: Node2D) -> void:
	state = State.FOLLOW
	var behind: float = BLOOD.behind[enemy.rank]
	_path.clear()
	_path.append(Vector3(enemy.global_position.x, enemy.global_position.y, 0.0))
	_clock = behind
	_play = 0.0
	_path.append(Vector3(c.global_position.x, c.global_position.y, _clock))
	_dropping_back = false
	_freeze = 0.0
	_rate = 1.0
	_rate_vel = 0.0


func _lose_trail() -> void:
	if state == State.FOLLOW:
		_freeze = BLOOD.lose
		squash = Vector2(1.2, 0.85)


## Whether the cat's hardly moved lately (by its trail).
func _cat_still() -> bool:
	if _path.size() < 2:
		return false
	var now := _path[-1]
	for i in range(_path.size() - 2, -1, -1):
		var p := _path[i]
		if Vector2(p.x, p.y).distance_to(Vector2(now.x, now.y)) >= BLOOD.still:
			return false
		if p.z <= now.z - BLOOD.still_time:
			return true
	return false


## Where the trail was at time `t`.
func _at(t: float) -> Vector2:
	if _path.is_empty():
		return enemy.global_position
	for i in range(1, _path.size()):
		var b := _path[i]
		if b.z >= t:
			var a := _path[i - 1]
			var f := clampf((t - a.z) / maxf(b.z - a.z, 0.0001), 0.0, 1.0)
			return Vector2(a.x, a.y).lerp(Vector2(b.x, b.y), f)
	var last := _path[-1]
	return Vector2(last.x, last.y)


## Drops the trail it's already past (keeping the point just behind it).
func _trim() -> void:
	var cut := 0
	while cut + 1 < _path.size() and _path[cut + 1].z < _play:
		cut += 1
	if cut > 0:
		_path = _path.slice(cut)


func _bleed(moved: float) -> void:
	_trail_left -= moved
	if _trail_left > 0.0:
		return
	_trail_left = BLOOD.trail_every
	# Onto the ground under it (none over a pit: no puddle), and not on top
	# of the last one (its path going up and down over the same spot).
	var from := _middle()
	var ray := PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, BLOOD.trail_drop), 1 | 64)
	var hit := get_world_2d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return
	var at: Vector2 = hit.position
	if _last_puddle.distance_to(at) < BloodDrop.WIDTH * 0.75:
		return
	_last_puddle = at
	# It drips: a drop falls from its body and the puddle forms where it lands.
	var fall := BloodFall.new()
	fall.ground_y = at.y
	fall.puddle_life = BLOOD.trail_life
	enemy.get_parent().add_child(fall)
	fall.global_position = Vector2(at.x, minf(from.y + enemy.art_size.y * 0.3, at.y))


## The red tether: the whole path it's about to take, from it to the cat, a
## soft ribbon of red cloud (a Line2D drawn with blood_tether.gdshader, whose
## cloud is fixed in the world so it doesn't jitter). The path is resampled
## every TETHER_STEP px along its length, so the ribbon's shape is steady too.
func _update_tether() -> void:
	var show := is_blood and state == State.FOLLOW and _path.size() >= 2
	if not show:
		if _tether:
			_tether.visible = false
		return
	if _tether == null:
		_tether = Line2D.new()
		_tether.name = "Tether"
		_tether.top_level = true  # (drawn in the world, not moving with the shade)
		_tether.width = TETHER_WIDTH
		_tether.joint_mode = Line2D.LINE_JOINT_ROUND
		_tether.begin_cap_mode = Line2D.LINE_CAP_ROUND
		_tether.end_cap_mode = Line2D.LINE_CAP_ROUND
		_tether.texture_mode = Line2D.LINE_TEXTURE_STRETCH
		var white := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		white.fill(Color.WHITE)
		_tether.texture = ImageTexture.create_from_image(white)  # (so it has UVs)
		var material := ShaderMaterial.new()
		material.shader = preload("res://shaders/blood_tether.gdshader")
		_tether.material = material
		_tether.z_index = -1
		enemy.add_child(_tether)
	var lift := Vector2(0.0, -enemy.art_size.y / 2.0)
	var raw := PackedVector2Array([enemy.global_position + lift])
	for p in _path:
		if p.z > _play:
			raw.append(Vector2(p.x, p.y) + lift)
	var c := cat()
	if c:
		raw.append(c.global_position + lift)  # (right up to the cat)
	var points := _resample(raw, TETHER_STEP)
	_tether.visible = points.size() >= 2
	_tether.global_position = Vector2.ZERO
	_tether.points = points


const TETHER_STEP := 4.0
const TETHER_WIDTH := 12.0


## Points every `step` px along a line (and its last point).
static func _resample(line: PackedVector2Array, step: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	if line.is_empty():
		return out
	out.append(line[0])
	var carry := 0.0  # how far past the last point placed
	for i in range(1, line.size()):
		var a := line[i - 1]
		var b := line[i]
		var seg := a.distance_to(b)
		var d := step - carry
		while d <= seg:
			out.append(a.lerp(b, d / seg))
			d += step
		carry = seg - (d - step)
	if out[-1].distance_to(line[-1]) > 0.5:
		out.append(line[-1])
	return out


# --- Shared ---------------------------------------------------------------------

func _bob(delta: float) -> void:
	_phase += delta * 2.0
	var want := _home + Vector2(sin(_phase * 0.5) * 4.0, sin(_phase) * 3.0)
	enemy.velocity = (want - enemy.global_position) * 4.0


## A clear line (solid walls only) from it to the cat.
func _in_view(c: Node2D) -> bool:
	var ray := PhysicsRayQueryParameters2D.create(_middle(), c.global_position + Vector2(0.0, -12.0), 1)
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()


func _middle() -> Vector2:
	return enemy.global_position + Vector2(0.0, -enemy.art_size.y / 2.0)


func _face(dx: float) -> void:
	if absf(dx) > 0.5:
		enemy.facing = int(signf(dx))
