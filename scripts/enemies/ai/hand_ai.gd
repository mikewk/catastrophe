class_name HandAI
extends EnemyAI
## Hands hide with only their fingertips showing (the rest is clipped away
## behind the surface: EnemyAI.clip_mode).
##
## hand_flesh (the scuttler): hides up in a ceiling or one-way platform, its
## fingertips hanging out. With the cat within a few tiles below, it drops
## and scuttles after it. Catching it, it climbs on the cat's back: half a
## heart every 2 s, and the cat 25% slower (several can ride, stacking). An
## up-scratch or a jump throws it off, stunned for 1 s and taking double
## damage. Losing the cat, it scuttles back and climbs into hiding. 3 health.
##
## hand_grave (the grasper): lies buried in the floor or a one-way platform,
## its fingertips poking up. A cat walking over or beside it (or landing on
## it) and it bursts up and grabs the cat's leg: pinned for 1.5 s, half a
## heart every 0.5 s, though a scratch or a jump breaks free at once. Then it
## sinks back down. It can only be hit while it's up. 2 health.
##
## Ranks:
## - hand_flesh: elite 50% faster, 6 health; ultra twice as fast, 6 health,
##   and it takes two up-scratches or jumps to throw off.
## - hand_grave: elite 4 health; ultra can't be killed, but a downward
##   scratch pogos off it, and any hit sends it under, stunned, for 4 s.

enum State { HIDDEN, DROP, CHASE, RIDE, THROWN, RETURN, CLIMB, BURIED, RISEN, GRIP, SINK, UNDER }

const TILE := 16.0
const SIGHT_MASK := 1 | 2
## hand_flesh can't see through one-way platforms either.
const FLESH_SIGHT_MASK := 1 | 2 | 64
## How much of a hidden hand shows: its fingertips.
const TIPS := 6.0
const ONE_WAY := 64
const ONE_WAY_THICK := 4.0
## How fast a ready hand_grave's fingertips poke back up.
const PEEK_SPEED := 40.0

const FLESH := {
	"health": [3, 6, 6], "speed": [60.0, 90.0, 120.0],
	# Drops with the cat this close across (and below, in view).
	"trigger_x": 48.0, "trigger_down": 200.0, "search": 320.0,
	"memory": 3.0,
	# Riding: damage, how often, and how many up-scratches or jumps throw it off.
	"ride_damage": 0.5, "ride_every": 2.0, "throws": [1, 1, 2],
	"stun": 1.0, "climb": 60.0,
}

const GRAVE := {
	"health": [2, 4, 4], "immune": [false, false, true],
	# Grabs a cat whose feet are this close across (either side), on its
	# surface; rises (hittable) at a cat this close across and this far above
	# it, in view, staying up while it's there and `risen_wait` after.
	"reach_x": 30.0, "rise_above": 190.0, "risen_wait": 0.6,
	"hold": 1.5, "grip_damage": 0.5, "grip_every": 0.5,
	"rest": 1.5, "sink": 0.3, "stun_under": 4.0,
}

var state := State.HIDDEN
var is_grave := false
var _timer := 0.0
var _cd := 0.0
var _unseen := 99.0
var _surface := 0.0  # world y of the surface it hides in
var _anchor_x := 0.0
var _anchored := false
var _throws_left := 0
var _tick := 0.0
var _held: Player


func setup() -> void:
	super.setup()
	is_grave = enemy.creature_id == "hand_grave"
	var r := enemy.rank
	var p: Dictionary = GRAVE if is_grave else FLESH
	enemy.max_health = p.health[r]
	enemy.health = enemy.max_health
	enemy.damage_scale = 1.0
	enemy.contact_hitbox.deactivate()  # its grabs are its attacks
	enemy.knockback_resistance = 0.6
	if is_grave:
		enemy.immune = GRAVE.immune[r]
		enemy.blocked.connect(func(_h: Hitbox) -> void: _knocked_under())
		state = State.BURIED
	else:
		speed_scale = FLESH.speed[r] / FLESH.speed[0]
		state = State.HIDDEN
	enemy.defeated.connect(_let_go)
	enemy.tree_exiting.connect(_let_go)


func behave(delta: float) -> void:
	if not _anchored:
		_anchor()
	_timer -= delta
	_cd -= delta
	if is_grave:
		_behave_grave(delta)
	else:
		_behave_flesh(delta)
	sprite_shift = Vector2(0.0, -enemy.art_size.y * clampf((1.0 - squash.y) / 2.0, 0.0, 1.0)) if squash.y < 0.0 else Vector2.ZERO


func animation() -> StringName:
	match state:
		State.CHASE, State.RETURN:
			return &"move"
		State.GRIP, State.RIDE:
			return &"attack"
	return &"idle"


func on_hit(hitbox: Hitbox) -> void:
	# Stunned after being thrown off: every hit counts twice.
	if state == State.THROWN and not hitbox.is_hazard:
		enemy.health -= hitbox.damage
		enemy.health_bar.show_health(enemy.health, enemy.max_health, false)
		if enemy.health <= 0 and not enemy.dead:
			enemy._die()


func forget_cat() -> void:
	super.forget_cat()
	var riding := state == State.RIDE
	_let_go()
	if is_grave:
		if state in [State.RISEN, State.GRIP]:
			_sink()
	elif riding:
		_off_the_cat()
		state = State.RETURN
	elif state == State.CHASE:
		state = State.RETURN


## Where it hides: the ceiling or platform above it (hand_flesh), or the
## floor or platform under it (hand_grave).
func _anchor() -> void:
	_anchored = true
	var p := enemy.global_position
	var space := get_world_2d().direct_space_state
	if is_grave:
		var q := PhysicsRayQueryParameters2D.create(p + Vector2(0.0, -8.0), p + Vector2(0.0, 40.0), 1 | 64)
		var hit := space.intersect_ray(q)
		_surface = hit.position.y if not hit.is_empty() else p.y
		_bury()
	else:
		var from := p + Vector2(0.0, -enemy.art_size.y)
		var q := PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, -FLESH.search), 1)
		var hit := space.intersect_ray(q)
		_surface = hit.position.y if not hit.is_empty() else from.y - 24.0
		# Rays pass up through one-way platforms, so look down from the
		# ceiling for the lowest one over it (its 4 px thick top).
		var top := _surface + 1.0
		for i in 8:
			var down := PhysicsRayQueryParameters2D.create(Vector2(p.x, top), Vector2(p.x, from.y), ONE_WAY)
			var platform := space.intersect_ray(down)
			if platform.is_empty():
				break
			_surface = platform.position.y + ONE_WAY_THICK
			top = platform.position.y + ONE_WAY_THICK + 1.0
		_anchor_x = p.x
		_hide()


# --- hand_flesh ---------------------------------------------------------------------

## Up in the ceiling, upside down, fingertips hanging below it.
func _hide() -> void:
	state = State.HIDDEN
	enemy.flying = true
	enemy.collision_mask = 0
	enemy.velocity = Vector2.ZERO
	enemy.global_position = Vector2(_anchor_x, _hide_y())
	enemy.hurtbox.invulnerable = true
	squash = Vector2(1.0, -1.0)
	clip_mode = 2
	clip_y = _surface


func _behave_flesh(delta: float) -> void:
	var c := cat() as Player
	if c and _sees(c):
		_unseen = 0.0
	else:
		_unseen += delta
	match state:
		State.HIDDEN:
			enemy.velocity = Vector2.ZERO
			enemy.global_position = Vector2(_anchor_x, _hide_y())
			squash = Vector2(1.0, -1.0)
			if c and absf(c.global_position.x - _anchor_x) <= FLESH.trigger_x \
					and c.global_position.y > _surface and c.global_position.y - _surface <= FLESH.trigger_down and _sees(c):
				_drop()
		State.DROP:
			enemy.velocity.x = 0.0
			if enemy.is_on_floor():
				state = State.CHASE
				squash = Vector2(1.3, 0.7)
		State.CHASE:
			if c == null or _unseen > FLESH.memory:
				state = State.RETURN
				return
			var dx := c.global_position.x - enemy.global_position.x
			var dir := signf(dx) if absf(dx) > 3.0 else 0.0
			enemy.velocity.x = dir * FLESH.speed[0] * speed_scale
			if dir != 0.0:
				enemy.facing = int(dir)
			if _touching(c):
				_ride(c)
		State.RIDE:
			if not is_instance_valid(_held) or _held.state == Player.State.DEAD:
				_let_go()
				_off_the_cat()
				state = State.RETURN
				return
			# On the cat's back, low over its shoulders.
			enemy.global_position = _held.global_position + Vector2(-float(_held.facing) * 5.0, -14.0)
			enemy.velocity = Vector2.ZERO
			enemy.facing = _held.facing
			_tick -= delta
			if _tick <= 0.0 and _held.sting(FLESH.ride_damage):
				_tick = FLESH.ride_every
		State.THROWN:
			squash = Vector2(1.0 + 0.1 * sin(_timer * 30.0), 1.0)
			if enemy.is_on_floor():
				enemy.velocity.x = move_toward(enemy.velocity.x, 0.0, 400.0 * delta)
			if _timer <= 0.0:
				enemy.hurtbox.invulnerable = false
				state = State.CHASE
		State.RETURN:
			if c and _unseen == 0.0 and _sees(c) and absf(c.global_position.x - enemy.global_position.x) < FLESH.trigger_x * 3.0:
				state = State.CHASE
				return
			var dx := _anchor_x - enemy.global_position.x
			if absf(dx) <= 2.0:
				state = State.CLIMB
				enemy.flying = true
				enemy.collision_mask = 0
				enemy.velocity = Vector2.ZERO
				return
			enemy.velocity.x = signf(dx) * FLESH.speed[0] * speed_scale
			enemy.facing = int(signf(dx))
		State.CLIMB:
			# Straight up into its hiding place.
			enemy.velocity = Vector2(0.0, -FLESH.climb)
			# Turning over as it reaches the top.
			if enemy.global_position.y <= _surface + enemy.art_size.y * 2.0:
				squash = squash.lerp(Vector2(1.0, -1.0), 0.2)
			if enemy.global_position.y <= _surface + enemy.art_size.y:
				_hide()


## Hanging upside down, its fingertips (the bottom of its flipped sprite, at
## its feet) poke TIPS below the surface; the rest is clipped away above it.
func _hide_y() -> float:
	return _surface + TIPS


func _drop() -> void:
	state = State.DROP
	clip_mode = 0
	enemy.flying = false
	enemy.collision_mask = 1 | 64
	enemy.hurtbox.invulnerable = false
	enemy.global_position = Vector2(_anchor_x, _surface + enemy.art_size.y + 1.0)
	enemy.velocity = Vector2.ZERO
	squash = Vector2(1.0, 1.0)
	_unseen = 0.0


func _ride(c: Player) -> void:
	state = State.RIDE
	_held = c
	_throws_left = FLESH.throws[enemy.rank]
	_tick = FLESH.ride_every
	enemy.flying = true
	enemy.collision_mask = 0
	enemy.hurtbox.invulnerable = true
	enemy.z_index = 1
	c.add_rider(enemy)


## The cat jumped or scratched upward, and this is the hand that feels it
## (the first on its back): one shake toward throwing it off.
func shake() -> void:
	if state != State.RIDE:
		return
	_throws_left -= 1
	if _throws_left > 0:
		squash = Vector2(1.3, 0.75)
		return
	var c := _held
	_let_go()
	_off_the_cat()
	state = State.THROWN
	_timer = FLESH.stun
	enemy.velocity = Vector2(-float(c.facing) * 90.0 if c else 0.0, -170.0)


## Back on its own feet, off the cat's back.
func _off_the_cat() -> void:
	enemy.flying = false
	enemy.collision_mask = 1 | 64
	enemy.z_index = 0
	enemy.hurtbox.invulnerable = false


# --- hand_grave ---------------------------------------------------------------------

## Down in the floor, fingertips poking up.
func _bury() -> void:
	state = State.BURIED
	enemy.flying = true
	enemy.collision_mask = 0
	enemy.velocity = Vector2.ZERO
	enemy.global_position.y = _buried_y(false)
	enemy.hurtbox.invulnerable = true
	clip_mode = 1
	clip_y = _surface
	squash = Vector2.ONE


func _behave_grave(delta: float) -> void:
	enemy.velocity = Vector2.ZERO
	var c := cat() as Player
	var dx := INF
	var above := INF
	if c:
		dx = absf(c.global_position.x - enemy.global_position.x)
		above = _surface - c.global_position.y
	match state:
		State.BURIED:
			# Waiting to grab again, it's out of sight; ready, its fingertips
			# poke back up.
			enemy.global_position.y = move_toward(enemy.global_position.y, _buried_y(_cd > 0.0), PEEK_SPEED * delta)
			if _cd > 0.0 or c == null or dx > GRAVE.reach_x:
				return
			if above <= 3.0 and above >= -3.0:
				_rise()
				_grip(c)
			elif above > 0.0 and above <= GRAVE.rise_above and _sees_from_ground(c):
				_rise()  # coming down on it: up it comes (and can be pogoed)
				_timer = GRAVE.risen_wait
		State.RISEN:
			if c and dx <= GRAVE.reach_x and absf(above) <= 3.0:
				_grip(c)
				return
			if c and dx <= GRAVE.reach_x and above > 0.0 and above <= GRAVE.rise_above:
				_timer = GRAVE.risen_wait  # stays up while the cat's over it
			if _timer <= 0.0:
				_sink()
		State.GRIP:
			if not is_instance_valid(_held) or _held.state == Player.State.DEAD:
				_let_go()
				_sink()
				return
			_tick -= delta
			# (a tick due as it lets go still lands: 3 in its 1.5 s)
			if _tick <= 0.001 and _held.sting(GRAVE.grip_damage):
				_tick += GRAVE.grip_every
			if _timer <= 0.0:
				_let_go()
				_sink()
		State.SINK:
			var t := clampf(1.0 - _timer / GRAVE.sink, 0.0, 1.0)
			enemy.global_position.y = lerpf(_surface, _buried_y(true), t)
			if _timer <= 0.0:
				_bury()
				enemy.global_position.y = _buried_y(true)
				_cd = GRAVE.rest
		State.UNDER:
			# Knocked under: dazed, out of sight, it can't grab until this
			# runs out; then its fingertips poke back up.
			enemy.global_position.y = _buried_y(true)
			if _timer <= 0.0:
				_bury()
				enemy.global_position.y = _buried_y(true)


## Where it lies buried: with its fingertips poking up, or `hidden`
## completely (stunned, or waiting to grab again).
func _buried_y(hidden: bool) -> float:
	return _surface + enemy.art_size.y + (1.0 if hidden else -TIPS)


## A clear view straight up from its surface (solid things only).
func _sees_from_ground(c: Node2D) -> bool:
	var from := Vector2(enemy.global_position.x, _surface - 2.0)
	var ray := PhysicsRayQueryParameters2D.create(from, c.global_position + Vector2(0.0, -8.0), SIGHT_MASK)
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()


func _rise() -> void:
	state = State.RISEN
	enemy.global_position.y = _surface
	clip_mode = 1
	clip_y = _surface
	enemy.hurtbox.invulnerable = false
	squash = Vector2(0.8, 1.3)
	enemy.sprite.attack()


func _grip(c: Player) -> void:
	state = State.GRIP
	_held = c
	_timer = GRAVE.hold
	_tick = GRAVE.grip_every
	c.pin(enemy)
	if not c.jumped.is_connected(_on_break_free):
		c.jumped.connect(_on_break_free)
		c.scratch_started.connect(_on_break_free_scratch)


func _on_break_free_scratch(_dir: Player.ScratchDir) -> void:
	_on_break_free()


## A scratch or a jump: free at once.
func _on_break_free() -> void:
	if state == State.GRIP:
		_let_go()
		_sink()


func _sink() -> void:
	state = State.SINK
	_timer = GRAVE.sink
	enemy.hurtbox.invulnerable = true


## An ultra's been hit (it can't be hurt): down it goes, dazed, for a while.
func _knocked_under() -> void:
	if state in [State.RISEN, State.GRIP, State.SINK]:
		_let_go()
		_bury()
		state = State.UNDER
		_timer = GRAVE.stun_under


# --- Shared ---------------------------------------------------------------------

## Lets go of the cat (whichever way it was holding it).
func _let_go() -> void:
	if is_instance_valid(_held):
		_held.remove_rider(enemy)
		_held.unpin(enemy)
		if _held.jumped.is_connected(_on_break_free):
			_held.jumped.disconnect(_on_break_free)
		if _held.scratch_started.is_connected(_on_break_free_scratch):
			_held.scratch_started.disconnect(_on_break_free_scratch)
	_held = null


func _touching(c: Node2D) -> bool:
	var d := c.global_position - enemy.global_position
	return absf(d.x) < 12.0 and absf(d.y) < 16.0


func _sees(c: Node2D) -> bool:
	var from := enemy.global_position + Vector2(0.0, 8.0 if state == State.HIDDEN else -8.0)
	if state == State.HIDDEN:
		from = Vector2(_anchor_x, _surface + 4.0)
	# Rays only stop at a one-way platform coming down onto it, so look both
	# ways: blocked either way, it can't see the cat.
	var to := c.global_position + Vector2(0.0, -12.0)
	var space := get_world_2d().direct_space_state
	return space.intersect_ray(PhysicsRayQueryParameters2D.create(from, to, FLESH_SIGHT_MASK)).is_empty() \
			and space.intersect_ray(PhysicsRayQueryParameters2D.create(to, from, FLESH_SIGHT_MASK)).is_empty()
