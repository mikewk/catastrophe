class_name CrowAI
extends EnemyAI
## crow_black: perches on the ground, hopping about and pecking. When the
## cat comes near, it caws, and every crow_black within 30 tiles takes off
## to circle over the cat: the murder. One at a time, every 0.5 s, a crow
## swoops down to peck the cat (half a heart) and flies back up. Hit while
## swooping, it breaks off and goes back up (if it lives). The murder
## settles (each crow landing on the ground under it) when the cat's dead or
## 30+ tiles away. 1 health; elite 2, ultra 4.
##
## crow_plague: flies back and forth in a straight line, turning at walls,
## and leaves a trail of plague cloud behind it (gone after 2 s) that locks
## out the cat's stamina for 2 s. It doesn't hurt to touch, but can be
## killed. 4 health; elite twice as fast, ultra three times.

enum State { PERCH, MURDER, SWOOP, BACK, SETTLE, PATROL }

const TILE := 16.0
const SIGHT_MASK := 1 | 2

const BLACK := {
	"health": [1, 2, 4],
	# Caws at a cat this close (and in view), raising every crow this close.
	"notice_x": 96.0, "notice_y": 64.0, "alarm": 30.0 * TILE,
	# The murder settles with the cat this far away.
	"settle": 30.0 * TILE,
	# Circling over the cat: how far up, how wide, how fast round.
	"circle_up": 72.0, "circle_wide": 60.0, "circle_turn": 1.6, "fly": 150.0,
	"swoop_every": 0.5, "swoop_speed": 230.0, "swoop_time": 0.9,
	# A crow that's swooped is back in the ring at least this long before
	# going again.
	"swoop_rest": 0.0, "peck": 0.5,
	# Perched: hops now and then, pecks at the ground.
	"hop_every": [1.0, 2.5], "hop": Vector2(40.0, -120.0),
}

const PLAGUE := {
	"health": 4, "speed": [40.0, 80.0, 120.0],
	# A puff of the trail every this far, lasting this long.
	"puff_every": 10.0, "life": 2.0, "lock": 2.0,
}

## When the next swoop may start (game time, s), shared by the whole murder.
static var _next_swoop := 0.0

var state := State.PERCH
var is_plague := false
var _timer := 0.0
var _rest := 0.0
var _angle := 0.0
var _dir := 1.0
var _trail := 0.0
var _hit_this_swoop := false
var _last_x := INF
## Pecks at the ground so far (for the tests).
var pecks := 0


func setup() -> void:
	super.setup()
	is_plague = enemy.creature_id == "crow_plague"
	var r := enemy.rank
	enemy.add_to_group(&"crows")
	if is_plague:
		enemy.max_health = PLAGUE.health
		speed_scale = PLAGUE.speed[r] / PLAGUE.speed[0]
		enemy.flying = true
		enemy.contact_hitbox.deactivate()  # harmless to touch
		_dir = float(enemy.facing)
		state = State.PATROL
	else:
		enemy.max_health = BLACK.health[r]
		enemy.flying = false  # starts perched on the ground
		enemy.contact_hitbox.heart_damage = BLACK.peck
		enemy.contact_hitbox.deactivate()  # it hurts only when it swoops
		enemy.contact_hitbox.hit_landed.connect(func(_t: Node) -> void: _hit_this_swoop = true)
		_angle = randf() * TAU
		_timer = randf_range(BLACK.hop_every[0], BLACK.hop_every[1])
	enemy.health = enemy.max_health
	enemy.damage_scale = 1.0


func behave(delta: float) -> void:
	_timer -= delta
	_rest -= delta
	if is_plague:
		_patrol(delta)
		return
	var c := cat()
	match state:
		State.PERCH:
			_perch(c)
		State.MURDER:
			if _should_settle(c):
				_settle()
				return
			_circle(c, delta)
			if _rest <= 0.0 and GameState.game_time() >= _next_swoop:
				_swoop(c)
		State.SWOOP:
			if _should_settle(c):
				_settle()
				return
			# Dives at the cat, right down to its feet (so it can't miss by
			# pulling up early), then back up.
			var to := (c.global_position + Vector2(0.0, -4.0)) - enemy.global_position
			enemy.velocity = enemy.velocity.move_toward(to.normalized() * BLACK.swoop_speed, 900.0 * delta)
			_face(enemy.velocity.x)
			if _hit_this_swoop or _timer <= 0.0 or enemy.global_position.y >= c.global_position.y - 1.0:
				_back()
		State.BACK:
			if _should_settle(c):
				_settle()
				return
			var spot := _circle_spot(c)
			_fly_to(spot, BLACK.fly)
			if enemy.global_position.distance_to(spot) < 12.0:
				state = State.MURDER
		State.SETTLE:
			if enemy.is_on_floor():
				_land()
			elif _timer <= 0.0:
				# Nothing under it: drop the rest of the way.
				enemy.flying = false


func animation() -> StringName:
	match state:
		State.PERCH:
			return &"idle"
		State.SWOOP:
			return &"attack"
	return &"move"


func on_hit(hitbox: Hitbox) -> void:
	if state == State.SWOOP and not hitbox.is_hazard:
		_back()  # breaks off the swoop
	elif state == State.PERCH and not is_plague:
		_caw()  # a crow that's hit knows the cat's there


func forget_cat() -> void:
	super.forget_cat()
	if state in [State.MURDER, State.SWOOP, State.BACK]:
		_settle()


# --- crow_black ---------------------------------------------------------------------

func _perch(c: Node2D) -> void:
	if enemy.is_on_floor():
		enemy.velocity.x = move_toward(enemy.velocity.x, 0.0, 10.0)
		if _timer <= 0.0:
			_timer = randf_range(BLACK.hop_every[0], BLACK.hop_every[1])
			if randf() < 0.5:
				enemy.sprite.attack()  # pecks at the ground
				pecks += 1
				squash = Vector2(1.1, 0.9)
			else:
				var dir := -1.0 if randf() < 0.5 else 1.0
				if not ground_ahead(dir, 10.0, 20.0) or wall_ahead(dir, 10.0):
					dir = -dir
				_face(dir)
				enemy.velocity = Vector2(dir * BLACK.hop.x, BLACK.hop.y)
		else:
			squash = squash.lerp(Vector2.ONE, 0.2)
	if c and absf(c.global_position.x - enemy.global_position.x) <= BLACK.notice_x * keenness() \
			and absf(c.global_position.y - enemy.global_position.y) <= BLACK.notice_y * keenness() and _sees(c):
		_caw()


## Raises the alarm: it and every crow_black within range take off.
func _caw() -> void:
	enemy.sprite.attack()
	for node in get_tree().get_nodes_in_group(&"crows"):
		var other := node as BestiaryEnemy
		if other == null or other.dead or not other.ai is CrowAI:
			continue
		var crow := other.ai as CrowAI
		if crow.is_plague or crow.state != State.PERCH:
			continue
		if other.global_position.distance_to(enemy.global_position) <= BLACK.alarm:
			crow._take_off()


func _take_off() -> void:
	state = State.BACK
	enemy.flying = true
	enemy.collision_mask = 0  # the murder flies over everything
	enemy.velocity = Vector2(randf_range(-40.0, 40.0), -160.0)
	_rest = randf_range(0.3, 1.0)
	squash = Vector2.ONE


func _should_settle(c: Node2D) -> bool:
	return c == null or c.global_position.distance_to(enemy.global_position) > BLACK.settle


## Its place in the ring over the cat, going round.
func _circle_spot(c: Node2D) -> Vector2:
	if c == null:
		return enemy.global_position
	return c.global_position + Vector2(cos(_angle) * BLACK.circle_wide, -BLACK.circle_up + sin(_angle) * 14.0)


func _circle(c: Node2D, delta: float) -> void:
	_angle = wrapf(_angle + BLACK.circle_turn * delta, 0.0, TAU)
	_fly_to(_circle_spot(c), BLACK.fly)


func _swoop(c: Node2D) -> void:
	if c == null:
		return
	_next_swoop = GameState.game_time() + BLACK.swoop_every
	state = State.SWOOP
	_timer = BLACK.swoop_time
	_hit_this_swoop = false
	enemy.contact_hitbox.activate()
	enemy.sprite.attack()


func _back() -> void:
	state = State.BACK
	_rest = BLACK.swoop_rest
	enemy.contact_hitbox.deactivate()
	enemy.velocity.y = minf(enemy.velocity.y, -60.0)


## Flies down to the ground under it.
func _settle() -> void:
	state = State.SETTLE
	enemy.contact_hitbox.deactivate()
	enemy.flying = false  # glides down under gravity...
	enemy.collision_mask = 1 | 64
	enemy.velocity = Vector2(enemy.velocity.x * 0.3, 0.0)
	_timer = 3.0
	# ...but not from inside a wall: up out of it first.
	var space := get_world_2d().direct_space_state
	var q := PhysicsPointQueryParameters2D.new()
	q.position = enemy.global_position + Vector2(0.0, -4.0)
	q.collision_mask = 1
	if not space.intersect_point(q).is_empty():
		var ray := PhysicsRayQueryParameters2D.create(enemy.global_position + Vector2(0.0, -400.0), enemy.global_position, 1)
		ray.hit_from_inside = false
		var hit := space.intersect_ray(ray)
		if not hit.is_empty():
			enemy.global_position.y = hit.position.y - 1.0


func _land() -> void:
	state = State.PERCH
	enemy.flying = false
	enemy.velocity = Vector2.ZERO
	squash = Vector2(1.2, 0.8)
	_timer = randf_range(BLACK.hop_every[0], BLACK.hop_every[1])


func _fly_to(spot: Vector2, speed: float) -> void:
	var to := spot - enemy.global_position
	var want := to.normalized() * minf(speed, to.length() * 4.0)
	enemy.velocity = enemy.velocity.lerp(want, 0.12)
	_face(enemy.velocity.x)


# --- crow_plague ---------------------------------------------------------------------

func _patrol(delta: float) -> void:
	var speed: float = PLAGUE.speed[0] * speed_scale
	# Turns at anything in its way: a wall, the wall just ahead, or a corner
	# it's caught on (it made next to no progress last frame).
	var x := enemy.global_position.x
	var stalled := _last_x != INF and absf(x - _last_x) < speed * delta * 0.25 and not GameState.enemies_frozen
	_last_x = x
	if enemy.is_on_wall() or wall_ahead(_dir, 2.0) or enemy.test_move(enemy.global_transform, Vector2(_dir * 2.0, 0.0)) or stalled:
		_dir = -_dir
		_last_x = INF  # (a frame to get going the other way)
	enemy.velocity = Vector2(_dir * speed, 0.0)
	enemy.facing = int(_dir)
	_trail += speed * delta
	if _trail >= PLAGUE.puff_every:
		_trail = 0.0
		var cloud := PlagueCloud.new()
		cloud.life = PLAGUE.life
		cloud.lock = PLAGUE.lock
		cloud.global_position = enemy.global_position + Vector2(-_dir * 6.0, -enemy.art_size.y * 0.45)
		enemy.get_parent().add_child.call_deferred(cloud)


# --- Shared ---------------------------------------------------------------------

func _face(dx: float) -> void:
	if absf(dx) > 1.0:
		enemy.facing = int(signf(dx))


func _sees(c: Node2D) -> bool:
	var ray := PhysicsRayQueryParameters2D.create(enemy.global_position + Vector2(0.0, -8.0), c.global_position + Vector2(0.0, -12.0), SIGHT_MASK)
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()
