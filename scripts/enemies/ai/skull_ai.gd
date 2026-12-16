class_name SkullAI
extends EnemyAI
## skull_ember (the pinball): a flaming skull bobbing in place. Seeing the
## cat, it winds up briefly and launches straight at it, trailing fire,
## ricocheting off walls a few times; then it floats dazed for a moment,
## easy to hit. Scratching it mid-flight bats it away like a ball: it flies
## off the way the scratch went (2 damage to each enemy it hits, harmless to
## the cat) until it hits a wall, then floats dazed. Touching it costs 1
## heart. 4 health.
##
## skull_void: drifts slowly after a cat within 20 tiles, passing through
## terrain, pausing for 2 s every 8-10 s. Once engaged its aura pulses on and
## off (4 s on, 2 s off): an undulating purple cloud 32 px round it that
## stings half a heart every 0.5 s. Harmless to touch. 2 health.
##
## Ranks:
## - skull_ember: elite sees the cat from further off, flies 50% faster, 6
##   health. Ultra flies 50% faster, turns toward the cat again at every
##   ricochet and never stops once engaged; nothing hurts it, but batted it
##   flies off until it hits a wall or an enemy, then bursts into a big
##   fireball (hurting the cat and enemies) and dies.
## - skull_void: elite 50% faster, 4 health; ultra twice as fast, never
##   pauses, 6 health.

enum State { BOB, WIND_UP, FLY, BATTED, DAZED, FOLLOW, PAUSE }

const TILE := 16.0

const EMBER := {
	"health": [4, 6, 6], "immune": [false, false, true],
	"sight": [8.0 * TILE, 12.0 * TILE, 8.0 * TILE],
	"speed": [160.0, 240.0, 240.0],
	"wind_up": 0.5, "ricochets": 3, "daze": 1.5,
	# Each leg of a flight (launch to ricochet, ricochet to ricochet) gives up
	# after this long, so it can't fly about forever.
	"flight": 1.5,
	# The elite drops fire sparks as it flies: one every `spark_every` s,
	# lasting `spark_life` s, half a heart to the cat.
	"sparks": [false, true, false], "spark_every": 0.15, "spark_life": 1.5, "spark_damage": 0.5,
	"retarget": [false, false, true], "endless": [false, false, true],
	"bat_speed": 280.0, "bat_damage": 2,
	# The ultra's dying fireball: how far it reaches, what it costs the cat
	# (hearts) and enemies (damage).
	"fireball_radius": 48.0, "fireball_hearts": 2.0, "fireball_damage": 3,
	# An endless ultra gives up the chase with the cat this far off.
	"lose": 24.0 * TILE,
}

const VOID := {
	"health": [2, 4, 6], "speed": [20.0, 30.0, 40.0],
	"engage": 20.0 * TILE, "lose": 25.0 * TILE,
	"pause_every": [8.0, 10.0], "pause": 2.0, "pauses": [true, true, false],
	"aura_radius": 32.0, "aura_on": 4.0, "aura_off": 2.0,
	"sting": 0.5, "sting_every": 0.5,
}

var state := State.BOB
var is_void := false
var _timer := 0.0
var _vel := Vector2.ZERO
var _bounces := 0
var _home := Vector2.ZERO
var _phase := 0.0
var _trail: FireTrail
var _bat_hitbox: Hitbox
var _spark_in := 0.0
# skull_void
var _aura: VoidAura
var _aura_timer := 0.0
var _pause_in := 0.0
var _sting_in := 0.0


func setup() -> void:
	super.setup()
	is_void = enemy.creature_id == "skull_void"
	var r := enemy.rank
	enemy.flying = true
	enemy.knockback_resistance = 1.0  # it goes where it's sent
	enemy.damage_scale = 1.0
	_phase = randf() * TAU
	_home = enemy.global_position
	if is_void:
		enemy.max_health = VOID.health[r]
		enemy.collision_mask = 0  # through terrain
		enemy.contact_hitbox.deactivate()  # its aura is its attack
		speed_scale = VOID.speed[r] / VOID.speed[0]
		_aura = VoidAura.new()
		_aura.radius = VOID.aura_radius
		_aura.position = Vector2(0.0, -enemy.art_size.y / 2.0)
		enemy.add_child(_aura)
		enemy.move_child(_aura, 0)  # drawn behind the skull
	else:
		enemy.max_health = EMBER.health[r]
		enemy.immune = EMBER.immune[r]
		enemy.collision_mask = 1 | 64  # walls and one-way platforms (it bounces off both)
		enemy.contact_hitbox.damage = 1
		enemy.contact_hitbox.heart_damage = 0.0
		speed_scale = EMBER.speed[r] / EMBER.speed[0]
		enemy.blocked.connect(_on_blocked)
		_bat_hitbox = Hitbox.new()
		_bat_hitbox.name = "BatHitbox"
		_bat_hitbox.collision_layer = 0
		_bat_hitbox.collision_mask = 32  # other enemies
		_bat_hitbox.damage = EMBER.bat_damage
		_bat_hitbox.knockback_force = 160.0
		_bat_hitbox.active = false
		var shape := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = 10.0
		shape.shape = circle
		shape.position = Vector2(0.0, -enemy.art_size.y / 2.0)
		_bat_hitbox.add_child(shape)
		enemy.add_child(_bat_hitbox)
		_bat_hitbox.hit_landed.connect(_on_bat_landed)
		enemy.tree_exiting.connect(func() -> void:
			if is_instance_valid(_trail):
				_trail.stop())
	enemy.health = enemy.max_health


func behave(delta: float) -> void:
	_timer -= delta
	if is_void:
		_behave_void(delta)
	else:
		_behave_ember(delta)


func animation() -> StringName:
	match state:
		State.WIND_UP, State.FLY, State.BATTED:
			return &"attack"
		State.FOLLOW:
			return &"move"
	return &"idle"


func charge() -> float:
	if state == State.WIND_UP:
		return clampf(1.0 - _timer / EMBER.wind_up, 0.0, 1.0)
	return 0.0


func charge_color() -> Color:
	return Color(1.0, 0.55, 0.15)


func on_hit(hitbox: Hitbox) -> void:
	# A hit mid-flight bats it away like a ball.
	if not is_void and state == State.FLY and is_cat_attack(hitbox):
		_bat(hitbox)


func forget_cat() -> void:
	super.forget_cat()
	if is_void:
		if state in [State.FOLLOW, State.PAUSE]:
			_disengage()
	elif state in [State.WIND_UP, State.FLY]:
		_daze()


# --- skull_ember ---------------------------------------------------------------------

func _behave_ember(delta: float) -> void:
	var r := enemy.rank
	match state:
		State.BOB, State.DAZED:
			if state == State.DAZED:
				# Dizzy: drifting to a stop, wobbling, dimmed.
				_vel = _vel.move_toward(Vector2.ZERO, 300.0 * delta)
				enemy.velocity = _vel
				squash = Vector2(1.0 + 0.08 * sin(_timer * 18.0), 1.0 - 0.08 * sin(_timer * 18.0))
				enemy.sprite.self_modulate = Color(0.7, 0.7, 0.75)
				if _timer <= 0.0:
					enemy.sprite.self_modulate = Color.WHITE
					squash = Vector2.ONE
					state = State.BOB
					_home = enemy.global_position
				return
			# Bobbing in place.
			_phase += delta * 3.0
			var want := _home + Vector2(0.0, sin(_phase) * 4.0)
			enemy.velocity = (want - enemy.global_position) * 8.0
			var c := cat_in_sight(EMBER.sight[r], EMBER.sight[r])
			if c:
				_face(c.global_position.x - enemy.global_position.x)
				state = State.WIND_UP
				_timer = EMBER.wind_up
		State.WIND_UP:
			enemy.velocity = Vector2.ZERO
			squash = Vector2(1.0 + 0.05 * sin(_timer * 50.0), 1.0)
			var c := cat()
			if c:
				_face(c.global_position.x - enemy.global_position.x)
			if _timer <= 0.0:
				squash = Vector2.ONE
				if c == null:
					state = State.BOB
					return
				_launch(_to_cat(c))
		State.FLY:
			_feed_trail()
			if EMBER.sparks[r]:
				_drop_sparks(delta)
			var c := cat()
			if EMBER.endless[r] and (c == null or c.global_position.distance_to(enemy.global_position) > EMBER.lose):
				_daze()
				return
			var normal := _surface_normal(delta)
			if normal != Vector2.ZERO:
				_bounces += 1
				if not EMBER.endless[r] and _bounces > EMBER.ricochets:
					_daze()
					return
				_vel = _vel.bounce(normal)
				_timer = EMBER.flight  # a fresh leg
				if EMBER.retarget[r] and c:
					_vel = _to_cat(c) * _vel.length()
				squash = Vector2(0.8, 1.2) if absf(normal.x) > 0.5 else Vector2(1.2, 0.8)
			else:
				squash = squash.lerp(Vector2.ONE, 0.25)
			if not EMBER.endless[r] and _timer <= 0.0:
				_daze()
				return
			enemy.velocity = _vel
			_face(_vel.x)
		State.BATTED:
			_feed_trail()
			if _surface_normal(delta) != Vector2.ZERO:
				if EMBER.immune[r]:
					_fireball()
				else:
					_daze()
				return
			enemy.velocity = _vel
			_face(_vel.x)


func _launch(dir: Vector2) -> void:
	state = State.FLY
	_bounces = 0
	_timer = EMBER.flight
	_vel = dir * EMBER.speed[0] * speed_scale
	enemy.velocity = _vel
	enemy.contact_hitbox.activate()


## Sent flying by the cat's hit, the way the hit went.
func _bat(hitbox: Hitbox) -> void:
	var dir := _bat_direction(hitbox)
	state = State.BATTED
	_vel = dir * EMBER.bat_speed
	enemy.velocity = _vel
	enemy.contact_hitbox.deactivate()  # it's the cat's ball now
	_bat_hitbox.activate()
	_bat_hitbox._already_hit.append(enemy.hurtbox)  # (not itself)
	squash = Vector2(1.3, 0.7)


## A scratch sends it along the scratch (forward, up or down); anything
## else (a spin, a pounce) straight away from the cat.
func _bat_direction(hitbox: Hitbox) -> Vector2:
	var p := cat_any()
	if p == null:
		return Vector2(float(enemy.facing), 0.0)
	if hitbox == p.scratch_hitbox:
		match p.scratch_dir:
			Player.ScratchDir.UP:
				return Vector2.UP
			Player.ScratchDir.DOWN:
				return Vector2.DOWN
		return Vector2(float(p.facing), 0.0)
	var away := _middle() - (p.global_position + Vector2(0.0, -12.0))
	return away.normalized() if away.length() > 1.0 else Vector2(float(p.facing), 0.0)


## The ultra can't be hurt, but any hit from the cat bats it.
func _on_blocked(hitbox: Hitbox) -> void:
	if is_cat_attack(hitbox) and state != State.BATTED and not enemy.dead:
		_bat(hitbox)


func _on_bat_landed(_target: Node) -> void:
	if EMBER.immune[enemy.rank] and state == State.BATTED:
		_fireball.call_deferred()


## The ultra's end: a big fireball, hurting the cat and enemies, and it dies.
func _fireball() -> void:
	if enemy.dead:
		return
	_bat_hitbox.deactivate()
	enemy.contact_hitbox.deactivate()
	var blast := AreaBlast.new()
	blast.name = "SkullFireball"
	blast.radius = EMBER.fireball_radius
	blast.heart_damage = EMBER.fireball_hearts
	blast.damage = EMBER.fireball_damage
	blast.hits_enemies = true
	blast.spread_time = 0.15
	blast.fade_time = 0.2
	blast.tint = Color(1.0, 0.5, 0.15)
	blast.rim = Color(1.0, 0.78, 0.4)
	blast.hot = Color(1.0, 0.95, 0.7)
	blast.flame = Color(1.0, 0.55, 0.12)
	blast.smoke = Color(0.45, 0.12, 0.05)
	enemy.get_parent().add_child(blast)
	blast.global_position = _middle()
	blast.blast()
	enemy._die()


func _daze() -> void:
	state = State.DAZED
	_timer = EMBER.daze
	enemy.contact_hitbox.activate()
	_bat_hitbox.deactivate()
	if is_instance_valid(_trail):
		_trail.stop()
	_trail = null


func _feed_trail() -> void:
	if not is_instance_valid(_trail):
		_trail = FireTrail.new()
		enemy.get_parent().add_child(_trail)
	_trail.add(_middle())


## The surface it ran into in its last move, if any.
func _wall_normal() -> Vector2:
	# (it only collides with the world, so anything it hit is a surface)
	if enemy.get_slide_collision_count() > 0:
		return enemy.get_slide_collision(0).get_normal()
	return Vector2.ZERO


## The surface it ran into in its last move (`_wall_normal`), or the
## underside of a one-way platform it's about to fly up into: the physics
## lets it through those from below, but it bounces off them both ways.
func _surface_normal(delta: float) -> Vector2:
	var normal := _wall_normal()
	if normal != Vector2.ZERO or _vel.y >= 0.0:
		return normal
	var half := enemy.art_size.x * 0.3
	var top := enemy.global_position.y - enemy.art_size.y * 0.7
	var rise := _vel.y * delta - 1.0
	var space := get_world_2d().direct_space_state
	for dx: float in [-half, 0.0, half]:
		var x := enemy.global_position.x + dx + _vel.x * delta
		# Rays only stop at a one-way platform coming down onto it, so look
		# down from where its top is going to where it is.
		var ray := PhysicsRayQueryParameters2D.create(Vector2(x, top + rise - 4.0), Vector2(x, top + 0.5), 64)
		if not space.intersect_ray(ray).is_empty():
			return Vector2.DOWN
	return Vector2.ZERO


## The elite's fire sparks, dropped as it flies.
func _drop_sparks(delta: float) -> void:
	_spark_in -= delta
	if _spark_in > 0.0:
		return
	_spark_in = EMBER.spark_every
	var spark := EmberSpark.new()
	spark.life = EMBER.spark_life
	spark.heart_damage = EMBER.spark_damage
	spark.velocity = Vector2(randf_range(-30.0, 30.0), randf_range(-20.0, 10.0))
	enemy.get_parent().add_child(spark)
	spark.global_position = _middle()


func _to_cat(c: Node2D) -> Vector2:
	var to := (c.global_position + Vector2(0.0, -12.0)) - _middle()
	return to.normalized() if to.length() > 1.0 else Vector2(float(enemy.facing), 0.0)


# --- skull_void ---------------------------------------------------------------------

func _behave_void(delta: float) -> void:
	var r := enemy.rank
	var c := cat()
	var d := INF if c == null else c.global_position.distance_to(enemy.global_position)
	match state:
		State.BOB:
			_phase += delta * 2.0
			var want := _home + Vector2(sin(_phase * 0.5) * 6.0, sin(_phase) * 4.0)
			enemy.velocity = (want - enemy.global_position) * 4.0
			if c and d <= VOID.engage:
				state = State.FOLLOW
				_pause_in = randf_range(VOID.pause_every[0], VOID.pause_every[1])
				# A gap first, so it doesn't arrive already stinging.
				_aura.on = false
				_aura_timer = VOID.aura_off
		State.FOLLOW, State.PAUSE:
			if c == null or d > VOID.lose:
				_disengage()
				return
			_cycle_aura(delta)
			if state == State.PAUSE:
				enemy.velocity = enemy.velocity.move_toward(Vector2.ZERO, 200.0 * delta)
				if _timer <= 0.0:
					state = State.FOLLOW
					_pause_in = randf_range(VOID.pause_every[0], VOID.pause_every[1])
				return
			var to := (c.global_position + Vector2(0.0, -12.0)) - _middle()
			var want := to.normalized() * VOID.speed[0] * speed_scale if to.length() > 2.0 else Vector2.ZERO
			enemy.velocity = enemy.velocity.lerp(want, 0.1)
			_face(to.x)
			if VOID.pauses[r]:
				_pause_in -= delta
				if _pause_in <= 0.0:
					state = State.PAUSE
					_timer = VOID.pause


## 4 s on, 2 s off, stinging the cat inside every 0.5 s while it's on.
func _cycle_aura(delta: float) -> void:
	_aura_timer -= delta
	if _aura_timer <= 0.0:
		_aura.on = not _aura.on
		_aura_timer = VOID.aura_on if _aura.on else VOID.aura_off
	_sting_in -= delta
	if _aura.has_cat():
		if _sting_in <= 0.0:
			var p := cat() as Player
			if p and p.sting(VOID.sting, 0.1):
				_sting_in = VOID.sting_every
	else:
		_sting_in = 0.0  # stings the moment the cat comes in


func _disengage() -> void:
	state = State.BOB
	_aura.on = false
	_home = enemy.global_position


# --- Shared ---------------------------------------------------------------------

func _middle() -> Vector2:
	return enemy.global_position + Vector2(0.0, -enemy.art_size.y / 2.0)


func _face(dx: float) -> void:
	if absf(dx) > 0.5:
		enemy.facing = int(signf(dx))


## The cat even if it's not targetable (to work out which way it hit).
func cat_any() -> Player:
	return get_tree().get_first_node_in_group(&"player") as Player
