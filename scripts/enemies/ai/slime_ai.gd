class_name SlimeAI
extends EnemyAI
## Slimes move by bouncing: a short squash, a hop, a squash on landing, a
## pause. The three kinds (settings in PRESETS):
##
##   slime_green  the basic one. Small hops back and forth; once the cat is
##                within about 5 tiles it hops toward it, and every few
##                seconds it crouches and lunges at it. Touch damage, 3 HP.
##   slime_blood  the aggressive one. Quicker, bigger hops; it notices the cat
##                from further away, lunges more often and further, and jumps
##                up onto ledges (and drops off them) to follow it.
##   slime_void   the sneaky one. Slow, and hard to knock back. When the cat
##                comes near it sinks into the floor, slides along under it as
##                a dark patch for a second or two, then comes up under or
##                beside the cat with a small burst. It can't be hit while
##                it's under the floor.
##
## Speeds are scaled by the enemy's rank, like its move_speed.

enum State { GROUND, CROUCH, AIR, SINK, UNDER, RISE }

const PRESETS := {
	"slime_green": {
		"hop_speed": 45.0, "hop_height": 10.0, "hop_pause": 0.5, "patrol": 48.0,
		"sight": 80.0, "sight_height": 40.0,
		"lunge_every": 3.0, "lunge_reach": 80.0, "crouch": 0.35, "lunge_height": 24.0, "lunge_speed": 150.0,
		"climb": 0.0, "drop": 0.0,
	},
	"slime_blood": {
		"hop_speed": 85.0, "hop_height": 20.0, "hop_pause": 0.25, "patrol": 64.0,
		"sight": 176.0, "sight_height": 96.0,
		"lunge_every": 1.5, "lunge_reach": 128.0, "crouch": 0.25, "lunge_height": 36.0, "lunge_speed": 240.0,
		"climb": 64.0, "drop": 64.0,
	},
	"slime_void": {
		"hop_speed": 25.0, "hop_height": 8.0, "hop_pause": 0.9, "patrol": 40.0,
		"sight": 96.0, "sight_height": 40.0,
		"lunge_every": 0.0,
		"climb": 0.0, "drop": 0.0,
		"knockback_resistance": 0.85,
		# Burrowing: sink, slide under the floor toward the cat, burst up.
		"burrow_every": 3.5, "sink": 0.4, "under_min": 1.0, "under_max": 2.0, "under_speed": 110.0,
		"rise_pop": 160.0, "burst_radius": 20.0,
	},
}

## Colour of the dark patch a burrowed void slime makes on the floor.
const PATCH_COLOR := Color(0.12, 0.05, 0.2, 0.85)
const PATCH_EDGE := Color(0.45, 0.25, 0.7, 0.9)

var p: Dictionary
var state := State.GROUND
var _timer := 0.0
var _patrol_dir := 1.0
var _lunge_cd := 0.0
var _burrow_cd := 0.0
var _under_time := 0.0
var _speed := 1.0  # rank scaling
var _patch: Node2D
var _burst: Hitbox
var _hunting := false
var _air_vx := 0.0
## Seconds since it last saw the cat while hunting; it keeps after the cat
## for MEMORY seconds out of sight (round a corner, over a ledge).
var _unseen := 0.0
const MEMORY := 2.0


func setup() -> void:
	super.setup()
	p = PRESETS.get(enemy.creature_id, PRESETS["slime_green"])
	_speed = speed_scale
	enemy.knockback_resistance = p.get("knockback_resistance", enemy.knockback_resistance)
	_patrol_dir = float(enemy.facing)
	_timer = randf() * p.hop_pause
	_lunge_cd = p.lunge_every * randf_range(0.5, 1.0)
	_burrow_cd = 0.3
	if p.has("burrow_every"):
		_make_patch()
		_make_burst()


func behave(delta: float) -> void:
	_timer -= delta
	_unseen += delta
	_lunge_cd -= delta
	_burrow_cd -= delta
	match state:
		State.GROUND:
			_ground()
		State.CROUCH:
			enemy.velocity.x = 0.0
			squash = Vector2(1.3, 0.7)
			if _timer <= 0.0:
				_lunge()
		State.AIR:
			if enemy.is_on_floor() and enemy.velocity.y >= 0.0:
				_land()
			else:
				# Keep pushing on: sliding up a wall it's jumping onto stops the
				# body's speed, and it carries on once it clears the top.
				enemy.velocity.x = _air_vx
		State.SINK:
			enemy.velocity.x = 0.0
			var t := clampf(1.0 - _timer / p.sink, 0.0, 1.0)
			squash = Vector2(1.0 + 0.5 * t, maxf(0.05, 1.0 - t))
			if t > 0.5:
				_set_under(true)
			if _timer <= 0.0:
				state = State.UNDER
				_under_time = 0.0
				enemy.sprite.visible = false
				_patch.visible = true
		State.UNDER:
			_under(delta)
		State.RISE:
			if _timer <= 0.0 and enemy.is_on_floor():
				_burst.deactivate()
				state = State.GROUND
				_timer = p.hop_pause
	if state == State.GROUND and enemy.is_on_floor():
		enemy.velocity.x = 0.0  # No sliding between hops.



func forget_cat() -> void:
	super.forget_cat()
	_hunting = false

func animation() -> StringName:
	return &"move" if state == State.AIR or state == State.RISE else &"idle"


func on_hit(_hitbox: Hitbox) -> void:
	# A hit while getting ready to lunge doesn't stop it; it just gets a moment.
	if state == State.GROUND:
		_timer = maxf(_timer, 0.3)


# --- On the ground --------------------------------------------------------------

func _ground() -> void:
	if not enemy.is_on_floor() or _timer > 0.0:
		return
	var target := cat_in_sight(p.sight * (1.4 if _hunting else 1.0), p.sight_height)
	if target:
		_unseen = 0.0
	elif _hunting and _unseen < MEMORY:
		target = cat()  # Still after it, from memory.
	_hunting = target != null
	if target:
		var dx := target.global_position.x - enemy.global_position.x
		var dir := signf(dx)
		enemy.facing = 1 if dx > 0.0 else -1
		if p.has("burrow_every") and _burrow_cd <= 0.0:
			_sink()
			return
		if p.lunge_every > 0.0 and _lunge_cd <= 0.0 and absf(dx) <= p.lunge_reach \
				and not wall_ahead(dir, clampf(absf(dx), 6.0, p.lunge_reach)):
			_crouch()
			return
		_hop(signf(dx), true, target)
	else:
		if absf(enemy.global_position.x - enemy._home.x) > p.patrol \
				and signf(enemy.global_position.x - enemy._home.x) == _patrol_dir:
			_patrol_dir = -_patrol_dir
		_hop(_patrol_dir, false, null)


## One hop along `dir`, unless a wall or a drop is in the way: patrolling,
## it turns round; hunting, it climbs or drops if it can, or waits.
func _hop(dir: float, hunting: bool, target: Node2D) -> void:
	if dir == 0.0:
		dir = _patrol_dir
	enemy.facing = 1 if dir > 0.0 else -1
	var speed: float = p.hop_speed * _speed
	var height: float = p.hop_height
	var reach := speed * air_time(height)
	if wall_ahead(dir, maxf(reach, 6.0)):
		var climb := wall_height(dir, p.climb) if hunting and p.climb > 0.0 else -1.0
		if climb > 0.0 and target.global_position.y < enemy.global_position.y + 8.0:
			_launch(dir * speed * 0.7, climb + 12.0)  # up onto the ledge
			return
		_turn_or_wait(hunting)
		return
	var drop: float = p.drop if hunting and target.global_position.y > enemy.global_position.y + 8.0 else 0.0
	if not ground_ahead(dir, reach + 4.0, drop + 2.0):
		_turn_or_wait(hunting)
		return
	_launch(dir * speed, height)


func _turn_or_wait(hunting: bool) -> void:
	if hunting:
		_timer = p.hop_pause  # Blocked: wait, watching the cat.
	else:
		_patrol_dir = -_patrol_dir
		_timer = p.hop_pause * 0.5


func _launch(vx: float, height: float) -> void:
	_air_vx = vx
	enemy.velocity = Vector2(vx, -jump_speed(height))
	squash = Vector2(0.8, 1.25)
	state = State.AIR


func _land() -> void:
	enemy.velocity.x = 0.0
	squash = Vector2(1.3, 0.75)
	state = State.GROUND
	_timer = p.hop_pause


# --- Lunging --------------------------------------------------------------------

func _crouch() -> void:
	state = State.CROUCH
	_timer = p.crouch
	enemy.sprite.attack()


func _lunge() -> void:
	var c := cat()
	var dx := (c.global_position.x - enemy.global_position.x) if c else float(enemy.facing) * 48.0
	var height: float = p.lunge_height
	var vx := clampf(dx / air_time(height), -p.lunge_speed * _speed, p.lunge_speed * _speed)
	enemy.facing = 1 if vx >= 0.0 else -1
	_launch(vx, height)
	_lunge_cd = p.lunge_every


# --- Burrowing (slime_void) ------------------------------------------------------

func _sink() -> void:
	state = State.SINK
	_timer = p.sink


func _under(delta: float) -> void:
	_under_time += delta
	var c := cat()
	var dx := (c.global_position.x - enemy.global_position.x) if c else 0.0
	var dir := signf(dx)
	var speed: float = p.under_speed * _speed
	var arrived := absf(dx) < 6.0
	# It can't leave its own floor: walls and drops stop it.
	if arrived or wall_ahead(dir, 6.0) or not ground_ahead(dir, 10.0, 2.0):
		enemy.velocity.x = 0.0
	else:
		enemy.velocity.x = dir * minf(speed, absf(dx) / delta)
	if (arrived and _under_time >= p.under_min) or _under_time >= p.under_max:
		_rise()


func _rise() -> void:
	state = State.RISE
	_timer = 0.25
	_set_under(false)
	enemy.sprite.visible = true
	_patch.visible = false
	squash = Vector2(0.75, 1.35)
	enemy.velocity = Vector2(0.0, -p.rise_pop)
	_burst.activate()
	_burst.get_node(^"Particles").restart()
	_burrow_cd = p.burrow_every
	_hunting = true


## Under the floor it can't hurt or be hurt.
func _set_under(under: bool) -> void:
	enemy.hurtbox.invulnerable = under
	enemy.health_bar.modulate.a = 0.0 if under else 1.0
	if under:
		enemy.contact_hitbox.deactivate()
	else:
		enemy.contact_hitbox.activate()


func _make_patch() -> void:
	_patch = Node2D.new()
	_patch.name = "Patch"
	_patch.visible = false
	_patch.draw.connect(_draw_patch)
	enemy.add_child.call_deferred(_patch)


func _draw_patch() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var w := roundf(11.0 + sin(t * 9.0) * 1.0)
	# A dark, rounded puddle on the floor with a glowing rim and bubbles.
	_patch.draw_rect(Rect2(-w, -3.0, w * 2.0, 3.0), PATCH_COLOR)
	_patch.draw_rect(Rect2(-w + 2.0, -4.0, w * 2.0 - 4.0, 1.0), PATCH_COLOR)
	_patch.draw_rect(Rect2(-w + 3.0, -5.0, w * 2.0 - 6.0, 1.0), PATCH_EDGE)
	_patch.draw_rect(Rect2(-w - 1.0, -2.0, 1.0, 2.0), PATCH_EDGE)
	_patch.draw_rect(Rect2(w, -2.0, 1.0, 2.0), PATCH_EDGE)
	for i in 3:  # bubbles rising off it
		var phase := fmod(t * 1.5 + i * 0.37, 1.0)
		_patch.draw_rect(Rect2(-6.0 + i * 5.0, -6.0 - phase * 8.0, 1.0, 1.0), Color(PATCH_EDGE, 1.0 - phase))


func _make_burst() -> void:
	_burst = Hitbox.new()
	_burst.name = "Burst"
	_burst.collision_layer = 0
	_burst.collision_mask = 16  # the cat's hurtbox
	_burst.damage = enemy.scaled_damage(1)
	_burst.active = false
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = p.burst_radius
	shape.shape = circle
	shape.position = Vector2(0.0, -8.0)
	_burst.add_child(shape)
	var bits := CPUParticles2D.new()
	bits.name = "Particles"
	bits.emitting = false
	bits.one_shot = true
	bits.amount = 14
	bits.lifetime = 0.45
	bits.explosiveness = 1.0
	bits.position = Vector2(0.0, -4.0)
	bits.direction = Vector2.UP
	bits.spread = 70.0
	bits.initial_velocity_min = 60.0
	bits.initial_velocity_max = 130.0
	bits.gravity = Vector2(0.0, 360.0)
	bits.scale_amount_min = 2.0
	bits.scale_amount_max = 3.0
	bits.color = Color(0.55, 0.3, 0.85)
	_burst.add_child(bits)
	enemy.add_child.call_deferred(_burst)


func _process(_delta: float) -> void:
	if _patch and _patch.visible:
		_patch.queue_redraw()
