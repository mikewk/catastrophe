class_name CubeAI
extends EnemyAI
## cube_gel: a heavy jelly cube. It sits still until it sees the cat (within
## about 8 tiles), then slides slowly after it; knockback barely moves it.
## The cat can stand on its top (a one-way platform that rides with it).
##
## Touching its sides gets the cat engulfed: half a heart at once, then half
## a heart every 0.5 s while it's held inside (the jelly goes see-through so
## it shows). It's held for hold_time (by rank: 1.5 s, 3 s, 6 s); each press
## of jump or attack takes 0.1 s off that (at most one press per 0.05 s).
## Then it's spat out upward, with the usual invulnerability. For 1.5 s
## after the cat hits it, its sides can't engulf the cat. Whenever its sides
## can't engulf (that, or just after spitting the cat out) it's translucent,
## pulsing faster and faster over the last 0.6 s before it can again.
##
## Every few seconds, with the cat close, it squashes and swells up tall over
## 1.5 s (a charging aura building too), then slams down over 2 tiles in
## front of it. A cat caught by the slam is dragged in and engulfed (the
## usual engulf damage, grace period or not). A pounce on its top does
## double damage.

enum State { IDLE, CHASE, SWELL, SLAM, HOLD }

## How tall the cat is inside it, to sit it in the middle.
const CAT_HEIGHT := 27.0

## By rank (normal, elite, ultra). Ultra never stops chasing once it has
## seen the cat.
const RANKS := {
	"health": [4, 6, 6],
	"speed": [1.0, 1.0, 1.5],
	"damage": [1.0, 1.0, 1.0],
}
const HOLD_TIME: Array[float] = [1.5, 3.0, 6.0]
const RELENTLESS: Array[bool] = [false, false, true]

const P := {
	"speed": 18.0, "sight": 128.0, "sight_height": 64.0, "memory": 3.0,
	"knockback_resistance": 0.9,
	# Engulfing.
	"bite": 0.5, "tick_damage": 0.5, "tick": 0.5, "mash": 0.1, "mash_gap": 0.05,
	"spit": Vector2(0.0, -340.0), "regrab": 1.2,
	# After the cat hits it, its sides don't engulf for this long.
	"grace": 1.5,
	# Translucent while it can't engulf; pulses over the last warn seconds,
	# speeding up from warn_from to warn_to pulses a second.
	"faded": 0.55, "warn": 0.6, "warn_from": 4.0, "warn_to": 12.0,
	# The slam: how close the cat must be, the swell, the reach in front.
	"slam_every": 3.5, "slam_near": 56.0, "swell": 1.5, "slam_reach": 32.0, "slam_time": 0.2,
	# A cat caught by the slam is dragged inside over this long.
	"pull_time": 0.2,
}

var state := State.IDLE
var hold_time := 1.5
var relentless := false
var _timer := 0.0
var _slam_cd := 1.5
var _regrab := 0.0
var _grace := 0.0
var _pulse := 0.0
var _unseen := 0.0
var _engaged := false
var _top_y := -20.0
var _held: Player
var _held_for := 0.0
var _hold_limit := 0.0
var _next_tick := 0.0
var _mash_cd := 0.0
var _pull_from := Vector2.ZERO
var _hold_at := Vector2.ZERO
var _top: AnimatableBody2D
var _engulf: Area2D
var _slam: Area2D


func setup() -> void:
	super.setup()
	use_rank_table(RANKS)
	hold_time = HOLD_TIME[enemy.rank]
	relentless = RELENTLESS[enemy.rank]
	enemy.knockback_resistance = P.knockback_resistance
	enemy.contact_hitbox.deactivate()  # it engulfs instead of bumping
	var size := enemy.art_size
	_top_y = -size.y
	_hold_at = Vector2(0.0, -maxf(size.y - CAT_HEIGHT, 0.0) / 2.0)
	_make_top(size)
	_make_engulf(size)
	_make_slam()
	enemy.defeated.connect(_let_go)
	enemy.defeated.connect(func() -> void: if is_instance_valid(_top): _top.queue_free())  # nothing to stand on as it melts


func behave(delta: float) -> void:
	_follow_top.call_deferred()
	_timer -= delta
	_slam_cd -= delta
	_regrab -= delta
	_grace -= delta
	_unseen += delta
	_mash_cd -= delta
	if state == State.HOLD:
		_hold(delta)
		return
	_fade(delta)
	_check_engulf()
	if state == State.HOLD:
		return
	match state:
		State.IDLE, State.CHASE:
			_chase()
		State.SWELL:
			enemy.velocity.x = 0.0
			var t := clampf(1.0 - _timer / (P.swell / ability_rate), 0.0, 1.0)
			# Squashes down first, then swells up tall.
			squash = Vector2(1.25, 0.75).lerp(Vector2(0.85, 1.35), smoothstep(0.0, 1.0, t))
			if _timer <= 0.0:
				_do_slam()
		State.SLAM:
			enemy.velocity.x = 0.0
			squash = Vector2(1.4, 0.6)
			_check_slam()
			if state == State.SLAM and _timer <= 0.0:
				state = State.CHASE if _engaged else State.IDLE


func animation() -> StringName:
	return &"move" if absf(enemy.velocity.x) > 1.0 else &"idle"


func charge() -> float:
	if state != State.SWELL:
		return 0.0
	return clampf(1.0 - _timer / (P.swell / ability_rate), 0.0, 1.0)


func charge_color() -> Color:
	return Color(0.75, 1.0, 0.95)


func forget_cat() -> void:
	super.forget_cat()
	_engaged = false
	if state in [State.CHASE, State.SWELL, State.SLAM]:
		state = State.IDLE


func on_hit(hitbox: Hitbox) -> void:
	if not hitbox.is_hazard:
		_grace = P.grace  # struck by the cat: its sides back off for a moment
	# A pounce on its top does double damage: take the hit's damage again.
	var c := cat() as Player
	if c and hitbox == c.pounce_hitbox and c.global_position.y <= enemy.global_position.y + _top_y + 10.0:
		enemy.health -= hitbox.damage
		enemy.health_bar.show_health(enemy.health, enemy.max_health, false)
		if enemy.health <= 0 and not enemy.dead:
			enemy._die()


# --- Chasing ---------------------------------------------------------------------

func _chase() -> void:
	if not enemy.is_on_floor():
		return
	var target := cat_in_sight(P.sight, P.sight_height)
	if target:
		_unseen = 0.0
		_engaged = true
	elif _engaged and (relentless or _unseen < P.memory):
		target = cat()
	else:
		_engaged = false
	if target == null:
		state = State.IDLE
		enemy.velocity.x = 0.0
		return
	state = State.CHASE
	var dx := target.global_position.x - enemy.global_position.x
	var dir := signf(dx)
	if absf(dx) > 2.0:
		enemy.facing = 1 if dir > 0.0 else -1
	if _slam_cd <= 0.0 and absf(dx) <= P.slam_near and absf(target.global_position.y - enemy.global_position.y) < 40.0:
		state = State.SWELL
		_timer = P.swell / ability_rate
		enemy.velocity.x = 0.0
		enemy.sprite.attack()
		return
	var speed: float = P.speed * speed_scale
	if absf(dx) < 4.0 or wall_ahead(dir, 6.0) or not ground_ahead(dir, 10.0, 2.0):
		enemy.velocity.x = 0.0  # under the cat, or blocked: wait
	else:
		enemy.velocity.x = dir * speed


# --- The slam --------------------------------------------------------------------

func _do_slam() -> void:
	state = State.SLAM
	_timer = P.slam_time
	_slam_cd = P.slam_every / ability_rate
	_slam.position = Vector2(float(enemy.facing) * (enemy.art_size.x / 2.0 + P.slam_reach / 2.0 - 4.0), -10.0)
	(_slam.get_node(^"Particles") as CPUParticles2D).restart()


## While it's slamming: a cat under the slam is dragged in and engulfed.
func _check_slam() -> void:
	for body in _slam.get_overlapping_bodies():
		var c := body as Player
		if c == null or c.is_invulnerable() or c.state == Player.State.DEAD or c.is_held():
			continue
		_grab(c, true)
		return


func _make_slam() -> void:
	_slam = Area2D.new()
	_slam.name = "Slam"
	_slam.collision_layer = 0
	_slam.collision_mask = 4  # the cat's body
	_slam.monitorable = false
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(P.slam_reach, 20.0)
	shape.shape = box
	_slam.add_child(shape)
	var dust := CPUParticles2D.new()
	dust.name = "Particles"
	dust.emitting = false
	dust.one_shot = true
	dust.amount = 12
	dust.lifetime = 0.4
	dust.explosiveness = 1.0
	dust.position = Vector2(0.0, 8.0)
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	dust.emission_rect_extents = Vector2(P.slam_reach / 2.0, 1.0)
	dust.direction = Vector2.UP
	dust.spread = 50.0
	dust.initial_velocity_min = 40.0
	dust.initial_velocity_max = 90.0
	dust.gravity = Vector2(0.0, 300.0)
	dust.scale_amount_min = 2.0
	dust.scale_amount_max = 3.0
	dust.color = Color(0.55, 0.85, 0.82)
	_slam.add_child(dust)
	enemy.add_child.call_deferred(_slam)


# --- Engulfing -------------------------------------------------------------------

func _check_engulf() -> void:
	if _regrab > 0.0 or _grace > 0.0 or state == State.SLAM:
		return
	for body in _engulf.get_overlapping_bodies():
		var c := body as Player
		if c == null or c.is_invulnerable() or c.state == Player.State.DEAD or c.is_held():
			continue
		# Standing on its top isn't touching its sides.
		if c.global_position.y <= enemy.global_position.y + _top_y + 4.0:
			continue
		_grab(c)
		return


## Takes the cat inside. Pulled (by the slam): it's dragged in from where it
## stands rather than snapped to the middle.
func _grab(c: Player, pulled := false) -> void:
	state = State.HOLD
	_held = c
	_held_for = 0.0
	_hold_limit = hold_time
	_next_tick = P.tick
	enemy.velocity.x = 0.0
	squash = Vector2(1.2, 0.85)
	_pull_from = c.global_position - enemy.global_position if pulled else _hold_at
	c.hold(enemy, _pull_from)
	c.hold_damage(P.bite * enemy.damage_scale)
	enemy.sprite.self_modulate.a = 0.45  # see-through, so the cat shows
	enemy.z_index = 1  # in front of the cat


func _hold(delta: float) -> void:
	enemy.velocity.x = 0.0
	if not is_instance_valid(_held) or not _held.is_held():
		_let_go()
		return
	# Struggling: each press of jump or attack gets it out a little sooner.
	if _mash_cd <= 0.0 and (Input.is_action_just_pressed(&"jump") or Input.is_action_just_pressed(&"attack")):
		_hold_limit -= P.mash
		_mash_cd = P.mash_gap
		squash = Vector2(1.1, 0.92)
	_held_for += delta
	# Dragged in by a slam: slides from where it was caught to the middle.
	var pull := smoothstep(0.0, 1.0, clampf(_held_for / P.pull_time, 0.0, 1.0))
	_held.set_hold_offset(_pull_from.lerp(_hold_at, pull))
	while _held_for >= _next_tick and _next_tick <= _hold_limit + 0.001:
		_held.hold_damage(P.tick_damage * enemy.damage_scale)
		_next_tick += P.tick
		if not is_instance_valid(_held) or not _held.is_held():
			_let_go()
			return
	if _held_for >= _hold_limit:
		_let_go()


## Translucent while its sides can't engulf, pulsing back to solid (faster
## and faster) over the last moments before they can.
func _fade(delta: float) -> void:
	var left := maxf(_grace, _regrab)
	var a := 1.0
	if left > 0.0:
		a = P.faded
		if left < P.warn:
			var t := 1.0 - left / P.warn
			_pulse += TAU * lerpf(P.warn_from, P.warn_to, t) * delta
			a = lerpf(P.faded, 1.0, 0.5 - 0.5 * cos(_pulse))
		else:
			_pulse = 0.0
	else:
		_pulse = 0.0
	enemy.sprite.self_modulate.a = a


## Spits the cat out upward (if it's still in there) and gets back to it.
func _let_go() -> void:
	if is_instance_valid(_held) and _held.is_held():
		_held.global_position = enemy.global_position + Vector2(0.0, _top_y - 2.0)
		_held.release_hold(P.spit)
	_held = null
	_regrab = P.regrab
	enemy.sprite.self_modulate.a = 1.0
	enemy.z_index = 0
	squash = Vector2(0.85, 1.3)
	if state == State.HOLD:
		state = State.CHASE


# --- Its body: a top to stand on, and sides that engulf ---------------------------

## The top goes where the cube went this frame (after its move).
func _follow_top() -> void:
	if is_instance_valid(_top) and _top.is_inside_tree():
		_top.global_position = enemy.global_position


func _make_top(size: Vector2) -> void:
	_top = AnimatableBody2D.new()
	_top.name = "Top"
	_top.collision_layer = 64  # one-way platforms
	_top.collision_mask = 0
	_top.sync_to_physics = true
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(maxf(size.x - 4.0, 8.0), 4.0)
	shape.shape = box
	shape.one_way_collision = true
	shape.position = Vector2(0.0, -size.y + 2.0)
	_top.add_child(shape)
	# Not a child of the cube: an AnimatableBody2D only carries riders when
	# it's moved itself, so it follows the cube from behave().
	enemy.get_parent().add_child.call_deferred(_top)
	_top.global_position = enemy.global_position
	enemy.add_collision_exception_with(_top)
	enemy.tree_exiting.connect(_top.queue_free)


func _make_engulf(size: Vector2) -> void:
	_engulf = Area2D.new()
	_engulf.name = "Engulf"
	_engulf.collision_layer = 0
	_engulf.collision_mask = 4  # the cat's body
	_engulf.monitorable = false
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	# Its sides: a little wider than the body, from the floor to just under
	# the top (so standing on it doesn't count).
	var h := maxf(size.y - 6.0, 6.0)
	box.size = Vector2(size.x + 4.0, h)
	shape.shape = box
	shape.position = Vector2(0.0, -h / 2.0)
	_engulf.add_child(shape)
	enemy.add_child.call_deferred(_engulf)
