class_name WispAI
extends EnemyAI
## Wisps fly (through one-way platforms) and notice a cat within about 10
## tiles that they can see.
##
## wisp_arcane (the caster): drifts in a lazy figure-eight and keeps its
## distance, backing off from a cat that comes close. Every few seconds it
## charges up (an aura) and fires a slow, gently homing orb (half a heart).
## The cat can scratch an orb to pop it; it fizzles out on its own after 2 s.
##
## wisp_ember (the kamikaze): drifts toward the cat. Close, it flares up for
## 1 s (an aura, and a telegraph spreading out from it to show the blast's
## reach, about a cat length), slowing to a quarter speed and harmless to
## touch, then bursts: 2
## hearts, and a few embers flung onto the floor that sting (half a heart).
## The burst kills it. Killed first, it doesn't burst.
##
## Ranks:
## - wisp_arcane: elite slowly follows the cat once it's in range, 4 health,
##   orbs 50% faster; ultra slowly follows, 6 health, orbs last until popped
##   (or it dies), casts twice as fast. At most 8 orbs out at once.
## - wisp_ember: elite moves 50% faster, a 50% bigger blast, 4 health; ultra
##   moves 150% faster, isn't slowed while flaring, 2 health, and survives
##   its bursts: it dims for 1 s, then can flare again.

enum State { DRIFT, CHARGE, FLARE }

const SIGHT_MASK := 1 | 2
const ONE_WAY_MASK := 64

const ARCANE := {
	"health": [2, 4, 6],
	"sight": 160.0, "memory": 3.0,
	# The figure-eight: how wide and tall, and how fast round it.
	"loop_w": 22.0, "loop_h": 8.0, "loop_rate": 1.1,
	# Keeping its distance: backs off inside `keep`; elite and ultra follow
	# (at `follow` px/s) out to `keep_far`.
	"keep": 80.0, "keep_far": 112.0, "back_off": 30.0, "follow": 18.0,
	"follows": [false, true, true],
	# Casting: how often, the charge-up, by rank (ultra twice as fast).
	"cast_every": [3.0, 3.0, 1.5], "charge": [0.8, 0.8, 0.4], "first_cast": 1.0,
	# The orb: speed by rank, how long it lasts (-1: until popped), turning.
	"orb_speed": [45.0, 67.5, 45.0], "orb_life": [2.0, 2.0, -1.0], "orb_turn": 1.6,
	"max_orbs": 8,
}

const EMBER := {
	"health": [1, 4, 2], "speed": [30.0, 45.0, 75.0],
	"sight": 160.0, "memory": 3.0,
	# The blast's reach (a cat length) by rank; flares with the cat this
	# close (a share of the reach).
	"radius": [32.0, 48.0, 32.0], "trigger": 1.08,
	# The flare: how long, how fast it moves meanwhile by rank (an ultra
	# isn't slowed), how fast the telegraph spreads.
	"flare": 1.0, "flare_speed": [0.25, 0.25, 1.0], "grow": 0.3,
	"damage": 2.0,
	# Embers flung out by the burst.
	"embers": 4, "ember_life": 3.0, "ember_damage": 0.5,
	# An ultra lives through its bursts, and rests this long after one.
	"survives": [false, false, true], "rest": 1.0,
}

var state := State.DRIFT
var is_ember := false
var blast_radius := 32.0
var _p: Dictionary
var _timer := 0.0
var _cd := 0.0
var _unseen := 99.0
var _t := 0.0
var _center := Vector2.ZERO
var _orbs: Array[ArcaneOrb] = []
var _blast: AreaBlast


func setup() -> void:
	super.setup()
	is_ember = enemy.creature_id == "wisp_ember"
	_p = EMBER if is_ember else ARCANE
	var r := enemy.rank
	enemy.max_health = _p.health[r]
	enemy.health = enemy.max_health
	speed_scale = 1.0
	enemy.damage_scale = 1.0
	enemy.contact_hitbox.damage = enemy.scaled_damage(enemy.base_contact_damage)
	enemy.collision_mask &= ~ONE_WAY_MASK
	_center = _middle()
	_t = randf() * TAU
	if is_ember:
		blast_radius = EMBER.radius[r]
		enemy.defeated.connect(_drop_blast)
		enemy.tree_exiting.connect(_drop_blast)
	else:
		_cd = ARCANE.first_cast
		if ARCANE.orb_life[r] < 0.0:
			# An ultra's orbs last until it dies.
			enemy.defeated.connect(_pop_orbs)
			enemy.tree_exiting.connect(_pop_orbs)


func behave(delta: float) -> void:
	_timer -= delta
	_cd -= delta
	var c := cat() as Node2D
	if c and _sees(c) and _middle().distance_to(_cat_middle(c)) <= _p.sight:
		_unseen = 0.0
	else:
		_unseen += delta
	var engaged: bool = c != null and _unseen <= _p.memory
	if is_ember:
		_behave_ember(c, engaged, delta)
	else:
		_behave_arcane(c, engaged, delta)


func animation() -> StringName:
	return &"move"


func charge() -> float:
	match state:
		State.CHARGE:
			return clampf(1.0 - _timer / ARCANE.charge[enemy.rank], 0.0, 1.0)
		State.FLARE:
			return clampf(1.0 - _timer / EMBER.flare, 0.0, 1.0)
	return 0.0


func charge_color() -> Color:
	return Color(1.0, 0.6, 0.25) if is_ember else Color(0.85, 0.6, 1.0)


func forget_cat() -> void:
	super.forget_cat()
	if state == State.CHARGE:
		state = State.DRIFT
	elif state == State.FLARE:
		_drop_blast()
		state = State.DRIFT
		enemy.contact_hitbox.activate()
	_center = _middle()


# --- wisp_arcane ---------------------------------------------------------------------

func _behave_arcane(c: Node2D, engaged: bool, delta: float) -> void:
	if engaged:
		var away := _center - _cat_middle(c)
		var dist := away.length()
		var dir := away / dist if dist > 0.01 else Vector2.UP
		if dist < ARCANE.keep:
			_shift_center(dir * ARCANE.back_off * delta)
		elif ARCANE.follows[enemy.rank] and dist > ARCANE.keep_far:
			_shift_center(-dir * ARCANE.follow * delta)
		if absf(away.x) > 2.0:
			enemy.facing = -1 if away.x > 0.0 else 1
	match state:
		State.DRIFT:
			_t += ARCANE.loop_rate * delta
			_drift_to(_center + Vector2(sin(_t) * ARCANE.loop_w, sin(2.0 * _t) * ARCANE.loop_h), delta)
			_orbs.assign(_orbs.filter(func(o: ArcaneOrb) -> bool: return is_instance_valid(o) and not o.is_popped()))
			if engaged and _unseen == 0.0 and _cd <= 0.0 and _orbs.size() < ARCANE.max_orbs:
				state = State.CHARGE
				_timer = ARCANE.charge[enemy.rank]
		State.CHARGE:
			enemy.velocity = enemy.velocity.lerp(Vector2.ZERO, 1.0 - exp(-8.0 * delta))
			squash = Vector2(1.0 + randf_range(-0.05, 0.05), 1.0 + randf_range(-0.05, 0.05))
			if _timer <= 0.0:
				_cast(c)
				state = State.DRIFT
				_cd = ARCANE.cast_every[enemy.rank]


## Moves the loop's centre, unless that would push it into a wall.
func _shift_center(by: Vector2) -> void:
	var ray := PhysicsRayQueryParameters2D.create(_center, _center + by + by.normalized() * 12.0, SIGHT_MASK)
	if get_world_2d().direct_space_state.intersect_ray(ray).is_empty():
		_center += by


func _cast(c: Node2D) -> void:
	enemy.sprite.attack()
	squash = Vector2(1.3, 0.75)
	var orb := ArcaneOrb.new()
	orb.speed = ARCANE.orb_speed[enemy.rank]
	orb.life = ARCANE.orb_life[enemy.rank]
	orb.turn = ARCANE.orb_turn
	orb.target = c
	var aim := (_cat_middle(c) - _middle()).normalized() if c else Vector2(float(enemy.facing), 0.0)
	orb.velocity = aim * orb.speed
	enemy.get_parent().add_child(orb)
	orb.global_position = _middle() + aim * 6.0
	_orbs.append(orb)


func _pop_orbs() -> void:
	for orb in _orbs:
		if is_instance_valid(orb):
			orb.pop()
	_orbs.clear()


# --- wisp_ember ---------------------------------------------------------------------

func _behave_ember(c: Node2D, engaged: bool, delta: float) -> void:
	var speed: float = EMBER.speed[enemy.rank]
	# An ultra resting after a burst: dim until it can flare again.
	var resting: bool = _cd > 0.0 and EMBER.survives[enemy.rank]
	enemy.sprite.self_modulate = Color(0.45, 0.4, 0.4) if resting else Color.WHITE
	match state:
		State.DRIFT:
			if not engaged:
				_t += delta
				_drift_to(_center + Vector2(sin(_t * 0.9) * 10.0, sin(_t * 1.7) * 5.0), delta)
				return
			_chase(_cat_middle(c), delta, speed)
			_center = _middle()
			if _cd <= 0.0 and _middle().distance_to(_cat_middle(c)) <= blast_radius * EMBER.trigger:
				_flare()
		State.FLARE:
			if c:
				_chase(_cat_middle(c), delta, speed * EMBER.flare_speed[enemy.rank])
			if is_instance_valid(_blast):
				_blast.global_position = _middle()
				var grow := clampf((EMBER.flare - _timer) / EMBER.grow, 0.0, 1.0)
				_blast.telegraph(charge(), 1.0 - (1.0 - grow) * (1.0 - grow))
			squash = Vector2.ONE * (1.0 + 0.15 * charge() + randf_range(-0.04, 0.04))
			if _timer <= 0.0:
				_burst()


func _flare() -> void:
	state = State.FLARE
	_timer = EMBER.flare
	# The burst is its attack: brushing the cat meanwhile doesn't count.
	enemy.contact_hitbox.deactivate()
	_drop_blast()
	_blast = AreaBlast.new()
	_blast.name = "EmberBlast"
	_blast.radius = blast_radius
	_blast.heart_damage = EMBER.damage
	_blast.spread_time = 0.12
	_blast.fade_time = 0.15
	_blast.tint = Color(1.0, 0.5, 0.15)
	_blast.rim = Color(1.0, 0.78, 0.4)
	_blast.hot = Color(1.0, 0.95, 0.7)
	_blast.flame = Color(1.0, 0.55, 0.12)
	_blast.smoke = Color(0.45, 0.12, 0.05)
	enemy.get_parent().add_child(_blast)
	_blast.global_position = _middle()


func _burst() -> void:
	if is_instance_valid(_blast):
		_blast.blast()
	_blast = null
	for i in EMBER.embers:
		var spark := EmberSpark.new()
		spark.life = EMBER.ember_life
		spark.heart_damage = EMBER.ember_damage
		var a := lerpf(-PI * 0.85, -PI * 0.15, (i + randf_range(0.2, 0.8)) / EMBER.embers)
		spark.velocity = Vector2.from_angle(a) * randf_range(90.0, 150.0)
		enemy.get_parent().add_child(spark)
		spark.global_position = _middle()
	state = State.DRIFT
	squash = Vector2(1.5, 1.5)
	if EMBER.survives[enemy.rank]:
		enemy.contact_hitbox.activate()
		_cd = EMBER.rest
	else:
		enemy._die()


## Gone with the wisp: a flare that never went off.
func _drop_blast() -> void:
	if is_instance_valid(_blast):
		_blast.queue_free()
	_blast = null


# --- Shared ---------------------------------------------------------------------

func _drift_to(target: Vector2, delta: float, speed := 60.0) -> void:
	var to := target - _middle()
	var want := to.limit_length(speed) if to.length() > 4.0 else to * (speed / 4.0)
	enemy.velocity = enemy.velocity.lerp(want, 1.0 - exp(-4.0 * delta))
	if is_ember and absf(to.x) > 2.0:
		enemy.facing = 1 if to.x > 0.0 else -1


## Straight at `target` at full `speed`, however close it is (it doesn't ease
## off near the cat), turning sharply to keep its speed.
func _chase(target: Vector2, delta: float, speed: float) -> void:
	var to := target - _middle()
	if to.length() > 0.5:
		enemy.velocity = enemy.velocity.lerp(to.normalized() * speed, 1.0 - exp(-12.0 * delta)).limit_length(speed)
		if enemy.velocity.length() < speed * 0.9:
			enemy.velocity = enemy.velocity.normalized() * speed if enemy.velocity.length() > 0.01 else to.normalized() * speed
	if absf(to.x) > 2.0:
		enemy.facing = 1 if to.x > 0.0 else -1


func _sees(c: Node2D) -> bool:
	var ray := PhysicsRayQueryParameters2D.create(_middle(), _cat_middle(c), SIGHT_MASK)
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()


func _middle() -> Vector2:
	return enemy.global_position + Vector2(0.0, -enemy.art_size.y / 2.0)


func _cat_middle(c: Node2D) -> Vector2:
	return c.global_position + Vector2(0.0, -12.0)
