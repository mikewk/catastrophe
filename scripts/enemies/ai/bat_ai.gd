class_name BatAI
extends EnemyAI
## Bats fly (no gravity), and both bite on touch.
##
## bat_brown (the basic one): hangs asleep, upside down, from the ceiling (or
## the underside of a one-way platform) above where it spawns. When the cat is
## within about 7 tiles across and in view, it drops off and flutters toward
## it on a jittery path, hovering above it. Every few seconds it winds up for
## 1 s (a charging aura), then dives at where the cat is and rises back up.
## Lose the cat for a while and it flies back to its roost and sleeps.
##
## bat_void (the tricky one): always awake, circling. With the cat within
## about 9 tiles across (at any height) and in view, it winds up a teleport
## (a dark purple aura) while a swirl of dark smoke marks where it will
## appear: the swirl starts between the cat and the bat (or as near the bat
## as it can), chases the cat for most of the wind-up, closing in on it,
## then stays put and thickens. The bat vanishes in a puff, appears in the swirl, hovers
## there as a warning (a violet aura), then darts straight at the cat for up
## to 2 s. A hit costs a heart and drains 50% of the starting energy, and
## ends the dart. If the dart hits a surface first, the bat is stunned for
## 2 s: it drops, harmless, and takes double damage.
##
## Ranks: elite and ultra move 50% faster and have double health; an ultra's
## hits on the cat heal it.

enum State { SLEEP, DROP, FLUTTER, WINDUP, DIVE, RISE, ROOST, CIRCLE, CHANNEL, WARN, DART, STUN }

## Health by subtype; ranks multiply it.
const HEALTH := {"bat_brown": 2, "bat_void": 3}
## By rank (normal, elite, ultra).
const RANK_HEALTH: Array[int] = [1, 2, 2]
const RANK_SPEED: Array[float] = [1.0, 1.5, 1.5]
const HEALS_ON_HIT: Array[bool] = [false, false, true]
## Health an ultra gets back for each hit on the cat.
const HEAL := 1
## What blocks a bat's view of the cat: the world and soft blocks.
const SIGHT_MASK := 1 | 2
## What a roost can be: the world, or a one-way platform's underside.
const ROOST_MASK := 1 | 64
const ONE_WAY_MASK := 64
## Directions round the cat tried for a teleport spot when the one straight
## toward the bat is blocked (nearest the bat first).
const SPOT_DIRECTIONS := 24

const BROWN := {
	# Waking: the cat this far across (and in view); roost search height.
	"wake_range": 112.0, "roost_search": 320.0,
	"drop_speed": 70.0, "drop_time": 0.3,
	# Fluttering: speed, where it hovers relative to the cat, the jitter.
	"speed": 48.0, "hover_above": 44.0, "hover_side": 36.0,
	"jitter": 55.0, "jitter_every": 0.12, "side_every": 2.5,
	# The dive: how often, the windup, its speed, how long at most, overshoot.
	"dive_every": 3.0, "first_dive": 1.2, "windup": 1.0,
	"dive_speed": 210.0, "dive_time": 0.8, "overshoot": 20.0,
	"rise_speed": 70.0, "rise_time": 0.6,
	# Out of view this long, it goes home to sleep.
	"give_up": 4.0,
}

const VOID := {
	# Circling while it waits.
	"circle_radius": 20.0, "circle_rate": 2.2, "speed": 40.0,
	# Noticing the cat (this far across, any height), and teleporting near it.
	"notice": 144.0, "blink_every": 2.0, "first_blink": 0.6,
	# The teleport's wind-up, and how long of it the swirl follows the cat.
	"channel": 1.2, "chase": 1.0,
	# How far from the cat the swirl starts, and how close it has crept by
	# the time it locks in place (it closes in steadily while it follows).
	"portal_start": 96.0, "portal_close": 32.0,
	"warn": 0.3,
	# The dart.
	"dart_speed": 170.0, "dart_time": 2.0, "stun": 2.0,
	# The share of the starting energy a hit drains.
	"drain": 0.5,
}

var state := State.CIRCLE
var is_void := false
var heals := false
var _timer := 0.0
var _cd := 0.0
var _unseen := 0.0
var _roost := Vector2.ZERO
var _has_roost := false
var _jitter := Vector2.ZERO
var _jitter_cd := 0.0
var _side := 1.0
var _side_cd := 0.0
var _dir := Vector2.ZERO
var _dive_left := 0.0
var _angle := 0.0
var _center := Vector2.ZERO
var _stars: CPUParticles2D
var _roosted := true
var _offset := Vector2.ZERO
var _locked := false
var _swirl: VoidSwirl


func setup() -> void:
	super.setup()
	is_void = enemy.creature_id == "bat_void"
	var r := enemy.rank
	enemy.max_health = HEALTH.get(enemy.creature_id, 2) * RANK_HEALTH[r]
	enemy.health = enemy.max_health
	speed_scale = RANK_SPEED[r]
	ability_rate = 1.0
	enemy.damage_scale = 1.0
	enemy.contact_hitbox.damage = enemy.scaled_damage(enemy.base_contact_damage)
	heals = HEALS_ON_HIT[r]
	enemy.contact_hitbox.hit_landed.connect(_on_bite)
	enemy.collision_mask &= ~ONE_WAY_MASK  # flies through one-way platforms
	_angle = randf() * TAU
	if is_void:
		state = State.CIRCLE
		_center = enemy.global_position
		_cd = VOID.first_blink
		_make_stars()
		enemy.defeated.connect(_drop_swirl)
		enemy.tree_exiting.connect(_drop_swirl)
	else:
		_roosted = false  # it finds its roost on its first frame, once it's in place


func behave(delta: float) -> void:
	_timer -= delta
	_cd -= delta
	if is_void:
		_behave_void(delta)
	else:
		_behave_brown(delta)


func animation() -> StringName:
	match state:
		State.SLEEP, State.STUN:
			return &"idle"
	return &"move"


func charge() -> float:
	match state:
		State.WINDUP:
			return clampf(1.0 - _timer / (BROWN.windup / ability_rate), 0.0, 1.0)
		State.CHANNEL:
			return clampf(1.0 - _timer / (VOID.channel / ability_rate), 0.0, 1.0)
		State.WARN:
			return clampf(1.0 - _timer / (VOID.warn / ability_rate), 0.0, 1.0)
	return 0.0


func charge_color() -> Color:
	if state == State.CHANNEL:
		return Color(0.32, 0.08, 0.5)  # dark purple, winding up the teleport
	return Color(0.85, 0.6, 1.0) if is_void else Color(1.0, 0.75, 0.45)


func on_hit(hitbox: Hitbox) -> void:
	if state == State.SLEEP:
		_wake()
	# Stunned: every hit counts twice.
	if state == State.STUN and not hitbox.is_hazard:
		enemy.health -= hitbox.damage
		enemy.health_bar.show_health(enemy.health, enemy.max_health, false)
		if enemy.health <= 0 and not enemy.dead:
			enemy._die()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	# Hanging upside down: the flipped sprite is lifted to hang from the top.
	sprite_shift = Vector2(0.0, -enemy.art_size.y * clampf((1.0 - squash.y) / 2.0, 0.0, 1.0)) if squash.y < 1.0 else Vector2.ZERO
	enemy.sprite.speed_scale = 0.25 if state == State.SLEEP else (0.4 if state == State.STUN else 1.0)


func forget_cat() -> void:
	super.forget_cat()
	if is_void:
		if state in [State.CHANNEL, State.WARN, State.DART]:
			_drop_swirl()
			_circle_here()
	elif state in [State.WINDUP, State.DIVE, State.RISE, State.DROP]:
		state = State.FLUTTER  # and, the cat forgotten, home to roost


## Its bite landed on the cat.
func _on_bite(_target: Node) -> void:
	if is_void:
		GameState.drain_energy(GameState.STARTING_ENERGY * VOID.drain)
		if state == State.DART:
			enemy.velocity *= 0.2
			_circle_here()  # got it: no need to fly on into a wall
	if heals and enemy.health < enemy.max_health and not enemy.dead:
		enemy.health = mini(enemy.health + HEAL, enemy.max_health)
		enemy.health_bar.show_health(enemy.health, enemy.max_health, false)


# --- bat_brown ---------------------------------------------------------------------

func _behave_brown(delta: float) -> void:
	if not _roosted:
		_find_roost()
	var c := cat()
	match state:
		State.SLEEP:
			enemy.velocity = Vector2.ZERO
			squash = Vector2(0.6, -1.0)  # wings folded, upside down
			if c and absf(c.global_position.x - enemy.global_position.x) <= BROWN.wake_range * keenness() and _sees(c):
				_wake()
		State.DROP:
			enemy.velocity = Vector2(0.0, BROWN.drop_speed)
			if _timer <= 0.0:
				_flutter()
		State.FLUTTER:
			if c and _sees(c):
				_unseen = 0.0
			else:
				_unseen += delta
			if c == null or _unseen > BROWN.give_up:
				state = State.ROOST if _has_roost else State.FLUTTER
				if not _has_roost:
					_hover(enemy._home, delta)  # nowhere to roost: hangs about home
				return
			_side_cd -= delta
			if _side_cd <= 0.0:
				_side_cd = BROWN.side_every * randf_range(0.6, 1.4)
				_side = -_side if randf() < 0.6 else _side
			_hover(c.global_position + Vector2(_side * BROWN.hover_side, -BROWN.hover_above), delta)
			if _cd <= 0.0 and _unseen == 0.0:
				state = State.WINDUP
				_timer = BROWN.windup / ability_rate
		State.WINDUP:
			# Hangs in the air, trembling, as the aura builds.
			enemy.velocity = enemy.velocity.lerp(Vector2.ZERO, 1.0 - exp(-10.0 * delta))
			squash = Vector2(1.0 + randf_range(-0.06, 0.06), 1.0 + randf_range(-0.06, 0.06))
			if _timer <= 0.0:
				if c == null:
					_flutter()
					return
				var to := _cat_center(c) - _center_of_bat()
				_dir = to.normalized()
				_dive_left = to.length() + BROWN.overshoot
				_timer = BROWN.dive_time
				state = State.DIVE
				enemy.sprite.attack()
		State.DIVE:
			var speed: float = BROWN.dive_speed * speed_scale
			enemy.velocity = _dir * speed
			squash = Vector2(0.85, 1.15)
			_dive_left -= speed * delta
			if _dive_left <= 0.0 or _timer <= 0.0 or enemy.get_slide_collision_count() > 0:
				state = State.RISE
				_timer = BROWN.rise_time
		State.RISE:
			enemy.velocity = Vector2(_dir.x * 20.0, -BROWN.rise_speed * speed_scale)
			if _timer <= 0.0 or enemy.is_on_ceiling():
				_flutter()
				_cd = BROWN.dive_every / ability_rate
		State.ROOST:
			if c and absf(c.global_position.x - enemy.global_position.x) <= BROWN.wake_range * keenness() and _sees(c):
				_flutter()
				return
			var to := _roost - enemy.global_position
			if to.length() < 3.0:
				enemy.global_position = _roost
				enemy.velocity = Vector2.ZERO
				state = State.SLEEP
				return
			enemy.velocity = to.limit_length(BROWN.speed * speed_scale) if to.length() > 12.0 else to * 4.0


## Hangs from the ceiling (or a platform's underside) above where it spawned.
func _find_roost() -> void:
	_roosted = true
	var from := enemy.global_position + Vector2(0.0, -enemy.art_size.y)
	var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, -BROWN.roost_search), ROOST_MASK)
	query.hit_from_inside = false
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		_has_roost = false
		state = State.FLUTTER
		_unseen = BROWN.give_up  # nothing to do until it sees the cat
		return
	_has_roost = true
	# Its body hangs just under the surface; the flipped sprite reaches up to it.
	_roost = Vector2(enemy.global_position.x, hit.position.y + enemy.art_size.y)
	enemy.global_position = _roost
	enemy._home = _roost
	state = State.SLEEP
	squash = Vector2(0.6, -1.0)


func _wake() -> void:
	state = State.DROP
	_timer = BROWN.drop_time
	_cd = BROWN.first_dive / ability_rate
	_unseen = 0.0


func _flutter() -> void:
	state = State.FLUTTER
	_unseen = 0.0


## Flutters toward `target` on a jittery path.
func _hover(target: Vector2, delta: float) -> void:
	_jitter_cd -= delta
	if _jitter_cd <= 0.0:
		_jitter_cd = BROWN.jitter_every
		_jitter = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * BROWN.jitter
	var to := target - enemy.global_position
	var speed: float = BROWN.speed * speed_scale
	var want := to.limit_length(speed) if to.length() > 8.0 else to * (speed / 8.0)
	enemy.velocity = enemy.velocity.lerp(want + _jitter, 1.0 - exp(-8.0 * delta))
	if absf(to.x) > 2.0:
		enemy.facing = 1 if to.x > 0.0 else -1


# --- bat_void ---------------------------------------------------------------------

func _behave_void(delta: float) -> void:
	var c := cat()
	match state:
		State.CIRCLE:
			_angle += VOID.circle_rate * delta
			var target := _center + Vector2(cos(_angle), sin(_angle) * 0.6) * VOID.circle_radius
			var to := target - enemy.global_position
			enemy.velocity = to.limit_length(VOID.speed * speed_scale * 2.0) if to.length() > 1.0 else Vector2.ZERO
			if _cd <= 0.0 and c and absf(c.global_position.x - enemy.global_position.x) <= VOID.notice and _sees(c):
				if not _start_channel(c):
					_cd = 0.4  # nowhere to go: try again soon
		State.CHANNEL:
			_channel(c, delta)
		State.WARN:
			# Hovers in place, bobbing slightly, as the aura builds.
			enemy.velocity = Vector2(0.0, sin(_timer * 18.0) * 10.0)
			if c and absf(c.global_position.x - enemy.global_position.x) > 2.0:
				enemy.facing = 1 if c.global_position.x > enemy.global_position.x else -1
			if _timer <= 0.0:
				_dir = ((_cat_center(c) - _center_of_bat()) if c else Vector2.DOWN).normalized()
				_timer = VOID.dart_time
				state = State.DART
				enemy.sprite.attack()
		State.DART:
			enemy.velocity = _dir * VOID.dart_speed * speed_scale
			squash = Vector2(0.8, 1.2) if absf(_dir.y) > absf(_dir.x) else Vector2(1.2, 0.8)
			if enemy.get_slide_collision_count() > 0:
				_stun()
			elif _timer <= 0.0:
				_circle_here()
		State.STUN:
			enemy.velocity.x = 0.0
			squash = Vector2(1.15, 0.85)
			if _timer <= 0.0:
				enemy.flying = true
				enemy.contact_hitbox.activate()
				_stars.emitting = false
				enemy.velocity = Vector2(0.0, -60.0)
				_center = enemy.global_position + Vector2(0.0, -24.0)
				state = State.CIRCLE


## Starts winding up a teleport, with a swirl at a free spot near the cat.
## False if there's nowhere to go.
func _start_channel(c: Node2D) -> bool:
	_offset = Vector2.ZERO
	_locked = false
	if not _find_spot(c, VOID.portal_start):
		return false
	state = State.CHANNEL
	_timer = VOID.channel / ability_rate
	_drop_swirl()
	_swirl = VoidSwirl.new()
	_swirl.name = "VoidSwirl"
	_swirl.intensity = 0.3
	enemy.get_parent().add_child(_swirl)
	_swirl.global_position = _cat_center(c) + _offset
	return true


## Hovering in place, aura building. The swirl follows the cat for the
## first part, creeping closer to it, then stays put and thickens until the
## bat goes.
func _channel(c: Node2D, delta: float) -> void:
	enemy.velocity = enemy.velocity.lerp(Vector2.ZERO, 1.0 - exp(-10.0 * delta))
	squash = Vector2(1.0 + randf_range(-0.05, 0.05), 1.0 + randf_range(-0.05, 0.05))
	if not is_instance_valid(_swirl):
		_circle_here()
		return
	var total: float = VOID.channel / ability_rate
	var chase: float = VOID.chase / ability_rate
	var elapsed := total - _timer
	if not _locked:
		# Closes in from portal_start to portal_close, then locks in place.
		_locked = elapsed >= chase
		var dist := lerpf(VOID.portal_start, VOID.portal_close, clampf(elapsed / maxf(chase, 0.01), 0.0, 1.0))
		if c:
			_chase_spot(c, dist)
		_swirl.intensity = 0.3
	else:
		_swirl.intensity = lerpf(0.35, 1.0, clampf((elapsed - chase) / maxf(total - chase, 0.01), 0.0, 1.0))
	if _timer <= 0.0:
		_teleport(_swirl.global_position)


## Vanishes in a puff and appears at `spot`, then hovers there as a warning.
func _teleport(spot: Vector2) -> void:
	if not _spot_free(spot):
		_drop_swirl()
		_circle_here()
		_cd = 0.4
		return
	_puff(_center_of_bat())
	enemy.global_position = spot + Vector2(0.0, enemy.art_size.y / 2.0)
	enemy.velocity = Vector2.ZERO
	_puff(spot)
	_swirl.vanish()
	_swirl = null
	squash = Vector2(0.5, 1.5)
	state = State.WARN
	_timer = VOID.warn / ability_rate


## Finds a free spot `dist` from the cat, in view of it, as an offset from
## the cat (in _offset): the spot straight between the cat and the bat if
## it can, otherwise whichever free spot is nearest the bat.
func _find_spot(c: Node2D, dist: float) -> bool:
	var cat_at := _cat_center(c)
	var bat_at := _center_of_bat()
	var toward_bat := (bat_at - cat_at).normalized()
	if toward_bat == Vector2.ZERO:
		toward_bat = Vector2.UP
	var around: Array[Vector2] = []
	for k in SPOT_DIRECTIONS:
		around.append(Vector2.from_angle(TAU * k / SPOT_DIRECTIONS) * dist)
	around.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		return (cat_at + a).distance_squared_to(bat_at) < (cat_at + b).distance_squared_to(bat_at))
	var offsets: Array[Vector2] = [toward_bat * dist]
	offsets.append_array(around)
	var space := get_world_2d().direct_space_state
	for offset in offsets:
		var spot := cat_at + offset
		if not _spot_free(spot):
			continue
		var ray := PhysicsRayQueryParameters2D.create(spot, cat_at, SIGHT_MASK)
		if not space.intersect_ray(ray).is_empty():
			continue
		_offset = offset
		return true
	return false


## Moves the swirl after the cat: never more than `dist` from it (that
## shrinks as the wind-up goes on), never closer than portal_close, and
## otherwise left where it is, so it trails the cat from whichever side
## it's on rather than holding an angle. Blocked, it edges round the
## obstacle, or waits.
func _chase_spot(c: Node2D, dist: float) -> void:
	var cat_at := _cat_center(c)
	var from_cat := _swirl.global_position - cat_at
	var length := from_cat.length()
	var dir := from_cat / length if length > 0.01 else Vector2.UP
	var want := clampf(length, VOID.portal_close, maxf(dist, VOID.portal_close))
	var space := get_world_2d().direct_space_state
	for turn: float in [0.0, 15.0, -15.0, 30.0, -30.0, 45.0, -45.0]:
		var spot := cat_at + dir.rotated(deg_to_rad(turn)) * want
		if not _spot_free(spot):
			continue
		var ray := PhysicsRayQueryParameters2D.create(spot, cat_at, SIGHT_MASK)
		if not space.intersect_ray(ray).is_empty():
			continue
		_swirl.global_position = spot
		return


## Room for the bat at `spot` (its middle).
func _spot_free(spot: Vector2) -> bool:
	var shape := CircleShape2D.new()
	shape.radius = maxf(enemy.art_size.x, enemy.art_size.y) / 2.0
	var params := PhysicsShapeQueryParameters2D.new()
	params.shape = shape
	params.transform = Transform2D(0.0, spot)
	params.collision_mask = SIGHT_MASK
	return get_world_2d().direct_space_state.intersect_shape(params, 1).is_empty()


func _drop_swirl() -> void:
	if is_instance_valid(_swirl):
		_swirl.queue_free()
	_swirl = null


func _stun() -> void:
	state = State.STUN
	_timer = VOID.stun
	enemy.flying = false  # it drops
	enemy.velocity = Vector2(-_dir.x * 40.0, 0.0)
	enemy.contact_hitbox.deactivate()
	_stars.emitting = true
	squash = Vector2(1.4, 0.6)


func _circle_here() -> void:
	state = State.CIRCLE
	_center = enemy.global_position
	_cd = VOID.blink_every / ability_rate


## A puff of dark smoke where it vanishes or appears.
func _puff(at: Vector2) -> void:
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.emitting = true
	p.amount = 14
	p.lifetime = 0.45
	p.explosiveness = 1.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 5.0
	p.direction = Vector2.UP
	p.spread = 180.0
	p.initial_velocity_min = 20.0
	p.initial_velocity_max = 55.0
	p.damping_min = 60.0
	p.damping_max = 90.0
	p.scale_amount_min = 2.0
	p.scale_amount_max = 4.0
	var fade := Gradient.new()
	fade.set_color(0, Color(0.45, 0.25, 0.65, 0.9))
	fade.set_color(1, Color(0.12, 0.06, 0.2, 0.0))
	p.color_ramp = fade
	p.z_index = 2
	enemy.get_parent().add_child(p)
	p.global_position = at
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)


## Dizzy sparks over its head while it's stunned.
func _make_stars() -> void:
	_stars = CPUParticles2D.new()
	_stars.name = "Stars"
	_stars.emitting = false
	_stars.amount = 5
	_stars.lifetime = 0.6
	_stars.position = Vector2(0.0, -enemy.art_size.y - 2.0)
	_stars.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_stars.emission_sphere_radius = 6.0
	_stars.gravity = Vector2.ZERO
	_stars.direction = Vector2.UP
	_stars.spread = 180.0
	_stars.initial_velocity_min = 4.0
	_stars.initial_velocity_max = 10.0
	_stars.orbit_velocity_min = 0.6
	_stars.orbit_velocity_max = 0.9
	_stars.scale_amount_min = 1.5
	_stars.scale_amount_max = 2.0
	_stars.color = Color(1.0, 0.92, 0.45)
	enemy.add_child.call_deferred(_stars)


# --- Shared ---------------------------------------------------------------------

## In view: nothing solid between the bat and the cat.
func _sees(c: Node2D) -> bool:
	var ray := PhysicsRayQueryParameters2D.create(_center_of_bat(), _cat_center(c), SIGHT_MASK)
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()


func _center_of_bat() -> Vector2:
	return enemy.global_position + Vector2(0.0, -enemy.art_size.y / 2.0)


func _cat_center(c: Node2D) -> Vector2:
	return c.global_position + Vector2(0.0, -10.0)
