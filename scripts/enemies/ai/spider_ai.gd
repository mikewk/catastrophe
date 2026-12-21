class_name SpiderAI
extends EnemyAI
## spider_black (the dropper): hangs still from the ceiling (or a platform's
## underside) above where it spawns. When the cat passes nearby below, it
## drops on a silk thread down to the cat's height, bites (1 heart), and
## climbs back up. A hit sets it swinging on its thread.
##
## spider_venom (the hunter): crawls along floors and up walls toward the
## cat. From a few tiles away it crouches (a green charging aura), then
## leaps at it. Its bite poisons: half a heart at once, then a heart more
## over the next 3 s (the cat tinted green meanwhile; a new bite starts the
## poison over). Now and then it spits a web blob that leaves a cobweb where
## it lands, slowing the cat until scratched down.
##
## Ranks:
## - spider_black: elite drops 50% faster, 4 health; ultra steers toward the
##   cat as it drops (its thread up to 20 degrees off straight), 6 health.
## - spider_venom: elite moves 50% faster, crawls ceilings too, 5 health;
##   ultra crawls ceilings too, leaps from further away, spits 2-3 blobs at a
##   time around the cat, 6 health.

enum State { HANG, DROP, BITE, CLIMB, CRAWL, CROUCH, LEAP, SPIT }

const SIGHT_MASK := 1 | 2
const SOLID_ONLY := 1
## One-way platforms: spider_venom walks on their tops (only).
const ONE_WAY := 64
const ROOST_MASK := 1 | 64
const AHEAD := 6.0
## How far from home a spider_venom paces while it has no cat to chase.
const IDLE_RANGE := 64.0

const BLACK := {
	"health": [3, 4, 6],
	# Hanging: how far it hangs below its anchor at rest; how far up it looks
	# for a ceiling.
	"rest_len": 6.0, "roost_search": 320.0,
	# Dropping: with the cat this close across (and below, in view), at this
	# speed by rank, down to the cat's height; then it bites, rests at the
	# bottom, and climbs back.
	"trigger_x": 40.0, "drop_speed": [200.0, 300.0, 200.0], "bite": 0.35,
	"climb_speed": 60.0, "rest": 1.2,
	# An ultra steers toward the cat as it drops, its thread at most this far
	# off straight.
	"steers": [false, false, true], "max_angle": 20.0, "steer_rate": 1.6,
	# Swinging: a hit's kick, the pull back to straight, and the damping.
	"swing_kick": 2.6, "swing_spring": 28.0, "swing_damp": 2.5,
}

const VENOM := {
	"health": [3, 5, 6], "speed": [26.0, 39.0, 26.0],
	"ceilings": [false, true, true],
	"sight": 176.0, "memory": 3.0,
	# The leap: from this close (by rank), after a crouch, then a rest.
	"leap_min": 20.0, "leap_range": [64.0, 64.0, 112.0], "crouch": 0.6, "leap_every": 2.0,
	# The bite's poison: half a heart at once (its contact damage), then
	# `poison_ticks` of `poison_amount` hearts, `poison_every` s apart.
	"bite": 0.5, "poison_ticks": 2, "poison_every": 1.5, "poison_amount": 0.5,
	# Spitting web: how often (s, at random in the range), from how far, and
	# how many blobs by rank (ultra: 2 or 3, spread round the cat).
	"spit_every": [4.0, 6.0], "first_spit": 2.0, "spit_min": 40.0, "spit_range": 128.0,
	"spit_windup": 0.35, "blobs_min": [1, 1, 2], "blobs_max": [1, 1, 3], "spread": 28.0,
}

var state := State.HANG
var is_venom := false
var _timer := 0.0
var _cd := 0.0
var _spit_cd := 0.0
var _unseen := 99.0

# spider_black: its thread.
var _anchor := Vector2.ZERO
var _len := 6.0
var _angle := 0.0
var _swing := 0.0
var _thread: Node2D
var _anchored := false

# spider_venom: the surface it's on (normal n, direction d, its point _feet).
var _n := Vector2.UP
var _d := Vector2.RIGHT
var _feet := Vector2.ZERO
var _mask := 0


func setup() -> void:
	super.setup()
	is_venom = enemy.creature_id == "spider_venom"
	var r := enemy.rank
	var p: Dictionary = VENOM if is_venom else BLACK
	enemy.max_health = p.health[r]
	enemy.health = enemy.max_health
	enemy.damage_scale = 1.0
	enemy.knockback_resistance = 1.0  # it holds on
	if is_venom:
		speed_scale = VENOM.speed[r] / VENOM.speed[0]
		enemy.contact_hitbox.heart_damage = VENOM.bite
		enemy.contact_hitbox.hit_landed.connect(_on_bite)
		_mask = enemy.collision_mask
		_cd = 0.5
		_spit_cd = VENOM.first_spit
		_attach(enemy.global_position, Vector2.UP, Vector2(float(enemy.facing), 0.0))
	else:
		enemy.contact_hitbox.damage = enemy.scaled_damage(enemy.base_contact_damage)
		enemy.flying = true
		enemy.collision_mask = 0  # it hangs where its thread puts it
		_make_thread()
		_anchored = false  # found on its first frame, once it's in place


func behave(delta: float) -> void:
	_timer -= delta
	_cd -= delta
	_spit_cd -= delta
	if is_venom:
		_behave_venom(delta)
	else:
		_behave_black(delta)
	if enemy.health_bar:
		enemy.health_bar.rotation = -enemy.rotation


func animation() -> StringName:
	match state:
		State.HANG, State.BITE, State.CROUCH, State.SPIT:
			return &"idle"
	return &"move"


func charge() -> float:
	if state == State.CROUCH:
		return clampf(1.0 - _timer / VENOM.crouch, 0.0, 1.0)
	return 0.0


func charge_color() -> Color:
	return Color(0.55, 1.0, 0.35)  # venom green


func on_hit(hitbox: Hitbox) -> void:
	if is_venom or hitbox.is_hazard:
		return
	# Knocked sideways on its thread: it swings.
	var origin := hitbox.global_position.x
	var cat := hitbox.get_parent() as Player
	if cat and hitbox == cat.scratch_hitbox:
		origin = cat.global_position.x
	var from := signf(enemy.global_position.x - origin)
	_swing += (from if from != 0.0 else 1.0) * BLACK.swing_kick
	# Hit on the way down: it gives up the attack and scurries back up,
	# harmless until it's home.
	if state == State.DROP:
		state = State.CLIMB
		enemy.contact_hitbox.deactivate()


func forget_cat() -> void:
	super.forget_cat()
	if is_venom:
		if state in [State.CROUCH, State.SPIT]:
			state = State.CRAWL
	elif state in [State.DROP, State.BITE]:
		state = State.CLIMB


# --- spider_black ---------------------------------------------------------------------

func _behave_black(delta: float) -> void:
	enemy.velocity = Vector2.ZERO
	if not _anchored:
		_find_anchor()
	var c := cat() as Node2D
	var rest: float = BLACK.rest_len
	var steer_to := 0.0
	match state:
		State.HANG:
			_len = move_toward(_len, rest, BLACK.climb_speed * delta)
			if _cd <= 0.0 and c and _cat_below(c):
				state = State.DROP
				enemy.sprite.attack()
		State.DROP:
			_len += BLACK.drop_speed[enemy.rank] * delta
			if BLACK.steers[enemy.rank] and c:
				var depth := maxf(_len, 1.0)
				var limit := deg_to_rad(BLACK.max_angle)
				steer_to = clampf(atan2(c.global_position.x - _anchor.x, depth), -limit, limit)
				_angle = move_toward(_angle, steer_to, BLACK.steer_rate * delta)
			# Down to the cat's height (its middle), or as far as it can go.
			var bottom := _anchor.y + _len * cos(_angle) + enemy.art_size.y
			var target_y: float = (c.global_position.y - 4.0) if c else bottom
			if bottom >= target_y or _blocked_below() or _len > BLACK.roost_search:
				state = State.BITE
				_timer = BLACK.bite
		State.BITE:
			if BLACK.steers[enemy.rank]:
				steer_to = _angle
			if _timer <= 0.0:
				state = State.CLIMB
		State.CLIMB:
			_len = move_toward(_len, rest, BLACK.climb_speed * delta)
			if _len <= rest + 0.01:
				state = State.HANG
				_cd = BLACK.rest
				enemy.contact_hitbox.activate()
	# The swing: a hit's kick, pulled back toward straight down (or toward
	# where an ultra is steering).
	if state != State.DROP or not BLACK.steers[enemy.rank]:
		_swing += (-BLACK.swing_spring * (_angle - steer_to) - BLACK.swing_damp * _swing) * delta
		_angle += _swing * delta
	_place()


## Puts it at the end of its thread, hanging head down along it.
func _place() -> void:
	enemy.global_position = _anchor + Vector2(sin(_angle), cos(_angle)) * _len
	enemy.rotation = PI - _angle
	if is_instance_valid(_thread):
		_thread.queue_redraw()


func _cat_below(c: Node2D) -> bool:
	var d := c.global_position - _anchor
	if absf(d.x) > BLACK.trigger_x or d.y <= 0.0 or d.y > BLACK.roost_search:
		return false
	var ray := PhysicsRayQueryParameters2D.create(_anchor + Vector2(0.0, 2.0), c.global_position + Vector2(0.0, -12.0), SIGHT_MASK)
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()


## Something solid just under it: it can't drop any further.
func _blocked_below() -> bool:
	var tip := enemy.global_position + Vector2(sin(_angle), cos(_angle)) * (enemy.art_size.y + 2.0)
	var query := PhysicsPointQueryParameters2D.new()
	query.position = tip
	query.collision_mask = SOLID_ONLY
	return not get_world_2d().direct_space_state.intersect_point(query, 1).is_empty()


func _find_anchor() -> void:
	var from := enemy.global_position + Vector2(0.0, -enemy.art_size.y)
	var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, -BLACK.roost_search), ROOST_MASK)
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	_anchor = hit.position if not hit.is_empty() else from + Vector2(0.0, -24.0)
	_anchored = true
	_len = BLACK.rest_len
	_angle = 0.0
	_swing = 0.0
	state = State.HANG
	enemy._home = _anchor
	_place()


func _make_thread() -> void:
	_thread = SilkThread.new()
	_thread.spider = self
	enemy.tree_entered.connect(func() -> void:
		if is_instance_valid(_thread) and _thread.get_parent() == null:
			enemy.get_parent().add_child(_thread), CONNECT_ONE_SHOT)
	if enemy.is_inside_tree():
		enemy.get_parent().add_child.call_deferred(_thread)
	enemy.tree_exiting.connect(func() -> void:
		if is_instance_valid(_thread):
			_thread.queue_free())
	enemy.defeated.connect(func() -> void:
		if is_instance_valid(_thread):
			_thread.queue_free())


func thread_ends() -> PackedVector2Array:
	return PackedVector2Array([_anchor, enemy.global_position])


## The silk a spider_black hangs from, drawn from its anchor to the spider.
class SilkThread:
	extends Node2D
	const COLOR := Color(0.86, 0.86, 0.82, 0.75)
	var spider: SpiderAI

	func _draw() -> void:
		if not is_instance_valid(spider):
			return
		var ends := spider.thread_ends()
		draw_line(to_local(ends[0]), to_local(ends[1]), COLOR, 1.0)


# --- spider_venom ---------------------------------------------------------------------

func _behave_venom(delta: float) -> void:
	var c := cat() as Node2D
	if c and _sees(c) and _body().distance_to(c.global_position) <= VENOM.sight:
		_unseen = 0.0
	else:
		_unseen += delta
	var engaged := c != null and _unseen <= VENOM.memory
	match state:
		State.CRAWL:
			_crawl(c if engaged else null, delta)
			_follow_feet(delta)
			if state != State.CRAWL or not engaged or _unseen > 0.0:
				return
			var dist := _body().distance_to(c.global_position + Vector2(0.0, -8.0))
			if _cd <= 0.0 and dist >= VENOM.leap_min and dist <= VENOM.leap_range[enemy.rank]:
				state = State.CROUCH
				_timer = VENOM.crouch
			elif _spit_cd <= 0.0 and dist >= VENOM.spit_min and dist <= VENOM.spit_range:
				state = State.SPIT
				_timer = VENOM.spit_windup
		State.CROUCH:
			squash = Vector2(1.25, 0.7)
			if _timer <= 0.0:
				_leap(c)
		State.SPIT:
			squash = Vector2(0.85, 1.2)
			if _timer <= 0.0:
				_spit(c)
				state = State.CRAWL
		State.LEAP:
			enemy.rotation = rotate_toward(enemy.rotation, 0.0, 10.0 * delta)
			_land_check()
	if state == State.CROUCH or state == State.SPIT:
		_follow_feet(delta)


## Keeps the body on its point on the surface, turned to stand on it.
func _follow_feet(delta: float) -> void:
	if state == State.LEAP:
		return
	enemy.global_position = _feet
	var want := Vector2.UP.angle_to(_n)
	enemy.rotation = rotate_toward(enemy.rotation, want, 14.0 * delta)


func _attach(feet: Vector2, normal: Vector2, dir: Vector2) -> void:
	state = State.CRAWL
	enemy.flying = true  # it holds on; no gravity
	enemy.collision_mask = 0  # it moves itself along the surface
	enemy.velocity = Vector2.ZERO
	_feet = feet
	_n = normal
	_d = dir if dir != Vector2.ZERO else Vector2(-normal.y, normal.x)
	if absf(_d.dot(_n)) > 0.5:
		_d = Vector2(-_n.y, _n.x)


func _crawl(c: Node2D, delta: float) -> void:
	enemy.velocity = Vector2.ZERO
	var t := Vector2(-_n.y, _n.x)
	if c:
		# Along the surface, whichever way gets it nearer the cat.
		var along := t.dot(c.global_position + Vector2(0.0, -6.0) - _feet)
		if absf(along) > 6.0:
			_d = t if along > 0.0 else -t
	elif _n.y < -0.5:
		# No cat: pace back and forth on the floor near home.
		_pace(delta)
		return
	else:
		# No cat, on a wall or ceiling: make its way back down to a floor.
		_d = t if t.y > 0.0 or (t.y == 0.0 and t.dot(_d) > 0.0) else -t
	var left: float = VENOM.speed[enemy.rank] * delta
	while left > 0.0 and state == State.CRAWL:
		var step := minf(left, 2.0)
		left -= step
		var on_platform := _on_platform_top(_feet)
		# Inner corner: a wall (or ceiling) ahead. Climb it, if it can.
		if _solid(_feet + _d * AHEAD + _n * 3.0):
			var new_n := -_d
			if not _can_cling(new_n):
				_d = -_d
				continue
			_feet = OozeAI._snap_to_face(_feet, _d)
			var old_n := _n
			_n = new_n
			_d = old_n
			_feet += _d * 1.0
			continue
		if _hazard_near(_feet + _d * 10.0 - _n * 4.0) or _hazard_near(_feet + _d * 10.0 + _n * 8.0):
			_d = -_d
		_feet += _d * step
		# On a one-way platform's top: carry on along it; off its end there's
		# nothing to go round, so it drops.
		if _on_platform_top(_feet):
			continue
		if on_platform and not _solid(_feet - _n * 2.0):
			_drop_off_end()
			return
		# Outer corner: nothing under it any more. Go round the edge, if it
		# can cling to what's round it; if not, it lets go and drops.
		if not _solid(_feet - _n * 2.0):
			var new_n := _d
			if not _can_cling(new_n) and _n.y > -0.5:
				_let_go()
				return
			if not _can_cling(new_n):
				_d = -_d
				_feet += _d * step
				continue
			_feet = OozeAI._snap_to_edge(_feet, _d)
			var old_d := _d
			_d = -_n
			_n = old_d
			_feet += _d * 1.0
	enemy.facing = 1 if _d.dot(Vector2.RIGHT.rotated(Vector2.UP.angle_to(_n))) > 0.0 else -1


## Idle on a floor: walks to and fro, turning at walls, edges, hazards and
## once it's `IDLE_RANGE` from home.
func _pace(delta: float) -> void:
	var left: float = VENOM.speed[enemy.rank] * delta
	while left > 0.0:
		var step := minf(left, 2.0)
		left -= step
		var ahead := _feet + _d * AHEAD
		var far := (_feet.x - enemy._home.x) * _d.x > IDLE_RANGE
		if far or _solid(ahead + _n * 3.0) or not (_solid(ahead - _n * 2.0) or _on_platform_top(ahead)) \
				or _hazard_near(_feet + _d * 10.0 - _n * 4.0) or _hazard_near(_feet + _d * 10.0 + _n * 8.0):
			_d = -_d
			continue
		_feet += _d * step
	enemy.facing = 1 if _d.x > 0.0 else -1


## Whether it can hold on to a surface facing `normal`: anything but a
## ceiling, unless it's an elite or ultra.
func _can_cling(normal: Vector2) -> bool:
	return normal.y <= 0.5 or VENOM.ceilings[enemy.rank]


func _let_go() -> void:
	state = State.LEAP
	enemy.flying = false
	enemy.collision_mask = _mask
	enemy.global_position = _body()
	enemy.velocity = Vector2.ZERO


## Off the end of a one-way platform: clear of its edge (its body would
## otherwise still rest on it), then falls.
func _drop_off_end() -> void:
	state = State.LEAP
	enemy.flying = false
	enemy.collision_mask = _mask
	enemy.rotation = 0.0
	enemy.global_position = _feet + _d * (enemy.art_size.x / 2.0 + 2.0)
	enemy.velocity = Vector2(_d.x * 40.0, 0.0)


func _leap(c: Node2D) -> void:
	_cd = VENOM.leap_every
	enemy.sprite.attack()
	var from := _body()
	var to := (c.global_position if c else from + Vector2(float(enemy.facing) * 48.0, 0.0))
	var dx := to.x - from.x
	var t := clampf((to - from).length() / 220.0, 0.3, 0.55)
	state = State.LEAP
	enemy.flying = false
	enemy.collision_mask = _mask
	enemy.global_position = from
	enemy.velocity = Vector2(dx / t, (to.y - from.y - 0.5 * enemy.gravity * t * t) / t)
	# Off a wall, push away from it first.
	enemy.velocity += _n * 40.0
	enemy.facing = 1 if dx > 0.0 else -1
	squash = Vector2(0.8, 1.25)


## In the air: catches hold of whatever it lands on.
func _land_check() -> void:
	if enemy.is_on_floor():
		squash = Vector2(1.3, 0.7)
		_attach(enemy.global_position, Vector2.UP, Vector2(float(enemy.facing), 0.0))
		_cd = maxf(_cd, 0.6)
		return
	for i in enemy.get_slide_collision_count():
		var hit := enemy.get_slide_collision(i)
		var normal := hit.get_normal()
		if absf(normal.x) > 0.7 or (normal.y > 0.7 and VENOM.ceilings[enemy.rank]):
			var n := Vector2(signf(normal.x), 0.0) if absf(normal.x) > 0.7 else Vector2.DOWN
			var point := hit.get_position()
			var feet := Vector2(roundf(point.x / 16.0) * 16.0, enemy.global_position.y - enemy.art_size.y / 2.0) if n.y == 0.0 else Vector2(enemy.global_position.x, roundf(point.y / 16.0) * 16.0)
			_attach(feet, n, Vector2(0.0, 1.0) if n.y == 0.0 else Vector2(float(enemy.facing), 0.0))
			return


func _spit(c: Node2D) -> void:
	_spit_cd = randf_range(VENOM.spit_every[0], VENOM.spit_every[1])
	if c == null:
		return
	enemy.sprite.attack()
	var count := randi_range(VENOM.blobs_min[enemy.rank], VENOM.blobs_max[enemy.rank])
	var from := _body() + _n * 4.0
	var spread: float = VENOM.spread
	var offsets: Array = [0.0] if count == 1 else ([-spread, spread] if count == 2 else [-spread, 0.0, spread])
	for off: float in offsets:
		var to := c.global_position + Vector2(off, -6.0)
		var blob := WebBlob.new()
		var t := clampf(absf(to.x - from.x) / 150.0, 0.45, 1.0)
		blob.velocity = Vector2((to.x - from.x) / t, (to.y - from.y - 0.5 * blob.fall_gravity * t * t) / t)
		enemy.get_parent().add_child(blob)
		blob.global_position = from


## Its bite: the poison, on top of the bite itself.
func _on_bite(target: Node) -> void:
	var victim := target as Player
	if victim == null and target:
		victim = target.get_parent() as Player  # the cat's hurtbox
	if victim:
		victim.poison(VENOM.poison_ticks, VENOM.poison_every, VENOM.poison_amount)


func _sees(c: Node2D) -> bool:
	var ray := PhysicsRayQueryParameters2D.create(_body(), c.global_position + Vector2(0.0, -12.0), SIGHT_MASK)
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()


## The middle of its body, off the surface it's on.
func _body() -> Vector2:
	if state == State.LEAP:
		return enemy.global_position + Vector2(0.0, -enemy.art_size.y / 2.0)
	return _feet + _n * (enemy.art_size.y / 2.0)


func _solid(point: Vector2) -> bool:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = point
	query.collision_mask = SOLID_ONLY
	return not get_world_2d().direct_space_state.intersect_point(query, 1).is_empty()


## Whether feet at `feet` stand on the top of a one-way platform (on a
## floor-facing surface, with no solid ground under them).
func _on_platform_top(feet: Vector2) -> bool:
	if _n.y > -0.5 or _solid(feet + Vector2(0.0, 2.0)):
		return false
	var query := PhysicsPointQueryParameters2D.new()
	query.position = feet + Vector2(0.0, 2.0)
	query.collision_mask = ONE_WAY
	return not get_world_2d().direct_space_state.intersect_point(query, 1).is_empty()


func _hazard_near(point: Vector2) -> bool:
	for hazard in get_tree().get_nodes_in_group(&"hazards"):
		if (hazard as Node2D).global_position.distance_squared_to(point) < 100.0:
			return true
	return false
