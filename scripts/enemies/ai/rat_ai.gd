class_name RatAI
extends EnemyAI
## Rats scurry about the floor near home: quick runs back and forth with
## stops to sniff, turning at walls and edges (never running off one).
##
## rat_grey (the scurrier): a cat within about 6 tiles, in view, and it
## dashes in to bite, then runs off a few tiles before turning back for
## another go. It won't run off an edge doing it. 2 health.
##
## rat_plague (the carrier): follows the cat, off edges if need be, jumping
## up to 4 tiles to keep after it. Its bite makes the cat sick: no energy
## refill for 3 s. When it dies it bursts into a cloud of flies that hangs
## there 2 s, stinging anything inside (the cat half a heart, enemies 1). 3
## health.
##
## Ranks:
## - rat_grey: elite drops off edges after the cat and jumps 3 tiles high,
##   4 health; ultra 20% faster, the same, jumps 6 tiles, 6 health.
## - rat_plague: elite 50% faster, jumps 6 tiles, 6 health; ultra 60%
##   faster, jumps 6 tiles, 8 health.
##
## A hit from the cat stuns a rat for 0.35 s (times the cat's stun_length):
## it pulses gently, and is harmless to touch.

enum State { RUN, SNIFF, DASH, RETREAT, PAUSE, CHASE }

const TILE := 16.0

## Stunned this long by a hit from the cat (times the cat's stun_length);
## harmless to touch meanwhile.
const STUN := 0.35
## While stunned it pulses gently, in size and brightness, this many times a
## second.
const STUN_PULSE := 8.0
const STUN_SWELL := 0.06
const STUN_BRIGHT := 0.35

const GREY := {
	"health": [2, 4, 6], "speed": [1.0, 1.0, 1.2],
	# Off edges after the cat, and how high (tiles) it can jump, by rank.
	"drops": [false, true, true], "jump": [0, 3, 6],
	"sight": 96.0, "sight_height": 64.0, "memory": 1.5,
	# Hit and run: dash in, then run off this far and pause before the next.
	"dash": 150.0, "dash_time": 1.2, "retreat": 110.0, "run_off": 48.0, "pause": 0.5,
}

const PLAGUE := {
	"health": [3, 6, 8], "speed": [1.0, 1.5, 1.6],
	"drops": [true, true, true], "jump": [4, 6, 6],
	"sight": 128.0, "sight_height": 96.0, "memory": 2.5,
	"chase": 60.0,
	# Its bite: sick for this long (no energy refill); then it backs off a moment.
	"sick": 3.0, "recoil": 0.4,
	# The fly cloud it bursts into.
	"cloud_life": 2.0, "cloud_radius": 20.0,
}

## Patrolling (both): runs this fast for a while, then stops to sniff,
## keeping within `range` px of home.
const PATROL := {"speed": 70.0, "run": [1.2, 2.8], "sniff": [0.5, 1.1], "range": 64.0}

signal rushing

var state := State.RUN
var is_plague := false
var _p: Dictionary
var _timer := 0.0
var _unseen := 99.0
var _dir := 1.0
var _run_from := 0.0
var _airborne := false
var _stun := 0.0
var _stunned_for := 0.0


func setup() -> void:
	super.setup()
	is_plague = enemy.creature_id == "rat_plague"
	_p = PLAGUE if is_plague else GREY
	var r := enemy.rank
	enemy.max_health = _p.health[r]
	enemy.health = enemy.max_health
	speed_scale = _p.speed[r]
	enemy.damage_scale = 1.0
	enemy.contact_hitbox.damage = enemy.scaled_damage(enemy.base_contact_damage)
	enemy.contact_hitbox.hit_landed.connect(_on_bite)
	_dir = float(enemy.facing)
	_timer = randf_range(PATROL.run[0], PATROL.run[1])
	if is_plague:
		enemy.defeated.connect(_burst_into_flies)


func behave(delta: float) -> void:
	if _stun > 0.0:
		# Stunned by a hit: it just slides to a stop (any knockback still
		# carries it).
		_stun -= delta
		_stunned_for += delta
		if enemy.is_on_floor():
			enemy.velocity.x = move_toward(enemy.velocity.x, 0.0, 500.0 * delta)
		# A gentle pulse, so the stun shows.
		var pulse := 0.5 - 0.5 * cos(TAU * STUN_PULSE * _stunned_for)
		squash = Vector2.ONE * (1.0 + STUN_SWELL * pulse)
		var glow := 1.0 + STUN_BRIGHT * pulse
		enemy.sprite.self_modulate = Color(glow, glow, glow)
		if _stun <= 0.0:
			_end_stun()
		return
	_timer -= delta
	var c := cat_in_sight(_p.sight, _p.sight_height)
	if c:
		_unseen = 0.0
	else:
		_unseen += delta
		if _unseen <= _p.memory:
			c = cat()
	var engaged: bool = c != null and _unseen <= _p.memory
	var on_floor := enemy.is_on_floor()
	match state:
		State.RUN, State.SNIFF:
			if engaged:
				_engage()
			else:
				_patrol(on_floor)
		State.DASH:
			_dash(c, on_floor)
		State.RETREAT:
			var speed: float = GREY.retreat * speed_scale
			if not _safe_ahead(_dir):
				enemy.velocity.x = 0.0  # never runs off an edge getting away
				_pause()
			else:
				enemy.velocity.x = _dir * speed
				if absf(enemy.global_position.x - _run_from) >= GREY.run_off or enemy.is_on_wall():
					_pause()
		State.PAUSE:
			enemy.velocity.x = move_toward(enemy.velocity.x, 0.0, 600.0 * delta)
			if _timer <= 0.0:
				if engaged:
					_engage()
				else:
					state = State.RUN
					_timer = randf_range(PATROL.run[0], PATROL.run[1])
		State.CHASE:
			if not engaged:
				state = State.RUN
				_timer = randf_range(PATROL.run[0], PATROL.run[1])
				return
			_chase(c, on_floor)
	if absf(enemy.velocity.x) > 1.0:
		enemy.facing = 1 if enemy.velocity.x > 0.0 else -1


func on_hit(hitbox: Hitbox) -> void:
	if is_cat_attack(hitbox):
		var p := get_tree().get_first_node_in_group(&"player") as Player
		_stun = STUN * (p.stun_length if p else 1.0)
		_stunned_for = 0.0
		if _stun > 0.0:
			enemy.contact_hitbox.deactivate()  # a stunned rat can't bite


func forget_cat() -> void:
	super.forget_cat()
	if _stun > 0.0:
		_stun = 0.0
		_end_stun()
	if state != State.RUN and state != State.SNIFF:
		state = State.RUN
		_timer = randf_range(PATROL.run[0], PATROL.run[1])


func _end_stun() -> void:
	enemy.sprite.self_modulate = Color.WHITE
	if not enemy.dead:
		enemy.contact_hitbox.activate()


func is_stunned() -> bool:
	return _stun > 0.0


func animation() -> StringName:
	if _stun > 0.0:
		return &"idle"
	match state:
		State.SNIFF, State.PAUSE:
			return &"idle"
	return &"move" if absf(enemy.velocity.x) > 1.0 else &"idle"


# --- Patrolling ---------------------------------------------------------------------

func _patrol(on_floor: bool) -> void:
	if not on_floor:
		return
	if state == State.SNIFF:
		enemy.velocity.x = 0.0
		if _timer <= 0.0:
			state = State.RUN
			_timer = randf_range(PATROL.run[0], PATROL.run[1])
			if randf() < 0.4:
				_dir = -_dir
		return
	var far: bool = (enemy.global_position.x - enemy._home.x) * _dir > PATROL.range
	if far or not _safe_ahead(_dir) or wall_ahead(_dir, 6.0):
		_dir = -_dir
	enemy.velocity.x = _dir * PATROL.speed * speed_scale
	if _timer <= 0.0:
		state = State.SNIFF
		_timer = randf_range(PATROL.sniff[0], PATROL.sniff[1])
		squash = Vector2(1.1, 0.92)


## Ground to step onto ahead, or a ledge it would happily drop off.
func _safe_ahead(dir: float) -> bool:
	return ground_ahead(dir, 10.0, 18.0)


func _drops() -> bool:
	return _p.drops[enemy.rank]


# --- After the cat ---------------------------------------------------------------------

func _engage() -> void:
	if is_plague:
		state = State.CHASE
		_timer = 0.0
	else:
		state = State.DASH
		rushing.emit()
		_timer = GREY.dash_time
		squash = Vector2(1.2, 0.85)


## rat_grey: in fast for a bite. A miss (or running out of floor) turns it
## into a retreat too.
func _dash(c: Node2D, on_floor: bool) -> void:
	if c == null or _timer <= 0.0:
		_retreat()
		return
	var dx := c.global_position.x - enemy.global_position.x
	var dir := signf(dx) if absf(dx) > 2.0 else _dir
	_dir = dir
	if on_floor and not _safe_ahead(dir) and not _drops():
		enemy.velocity.x = 0.0
		_retreat()
		return
	enemy.velocity.x = dir * GREY.dash * speed_scale
	if on_floor:
		_jump_after(c, dir)


## rat_plague: keeps after the cat, off edges and up ledges.
func _chase(c: Node2D, on_floor: bool) -> void:
	if _timer > 0.0:
		return  # backing off after a bite
	var dx := c.global_position.x - enemy.global_position.x
	var dir := signf(dx) if absf(dx) > 4.0 else 0.0
	if dir != 0.0:
		_dir = dir
	enemy.velocity.x = dir * PLAGUE.chase * speed_scale
	if on_floor:
		_jump_after(c, _dir)


## Up a ledge in the way, or onto a platform the cat is on, if it's within
## the rat's jump.
func _jump_after(c: Node2D, dir: float) -> void:
	var max_jump: float = _p.jump[enemy.rank] * TILE
	if max_jump <= 0.0:
		return
	var rise := enemy.global_position.y - c.global_position.y
	if wall_ahead(dir, 6.0):
		var h := wall_height(dir, max_jump)
		if h > 0.0:
			enemy.velocity.y = -jump_speed(h + 6.0)
			return
	# The cat up on a platform nearly overhead.
	if rise >= 20.0 and rise <= max_jump and absf(c.global_position.x - enemy.global_position.x) < 40.0:
		enemy.velocity.y = -jump_speed(rise + 8.0)


func _retreat() -> void:
	state = State.RETREAT
	var c := cat()
	_dir = -signf(c.global_position.x - enemy.global_position.x) if c else -_dir
	if _dir == 0.0:
		_dir = -float(enemy.facing)
	_run_from = enemy.global_position.x


func _pause() -> void:
	state = State.PAUSE
	_timer = GREY.pause
	var c := cat()
	if c:
		enemy.facing = 1 if c.global_position.x > enemy.global_position.x else -1


## Its bite landed: a grey rat runs off; a plague rat makes the cat sick.
func _on_bite(_target: Node) -> void:
	if is_plague:
		GameState.sicken(PLAGUE.sick)
		_timer = PLAGUE.recoil
		enemy.velocity.x = -_dir * 80.0
	elif state == State.DASH:
		_retreat()


func _burst_into_flies() -> void:
	var cloud := FlyCloud.new()
	cloud.life = PLAGUE.cloud_life
	cloud.radius = PLAGUE.cloud_radius
	enemy.get_parent().add_child.call_deferred(cloud)
	cloud.position = enemy.position + Vector2(0.0, -8.0)
