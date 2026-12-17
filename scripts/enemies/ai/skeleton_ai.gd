class_name SkeletonAI
extends EnemyAI
## Skeletons walk the ground, turning at walls and edges.
##
## skeleton_bone: paces the whole platform it's on until it sees the cat,
## walks up to it and swings after a short wind-up (1 heart). It never falls
## off an edge or jumps to reach the cat: it waits at the edge. Killed, it collapses into a
## bonepile_bone of its rank (flagged a former skeleton). 3 health.
##
## skeleton_cursed: keeps its distance (backing off a cat that comes close,
## never off an edge) and throws a femur like a boomerang straight at the cat
## (up or down at it, if it's higher or lower): it flies out past the cat,
## turns, and comes back the same way (half a heart each way;
## nothing stops it). 3 health.
##
## Ranks:
## - skeleton_bone: elite 4 health, 25% faster, lunges 2 tiles into its
##   swing; ultra 6 health, 50% faster, lunges 3 tiles, half the wind-up.
## - skeleton_cursed: elite 4 health, 2 bones out at once (it throws again as
##   the first turns back), bones 25% faster; ultra 6 health, 3 bones out at
##   once, bones 25% faster and homing gently on the cat on their way back.
##
## A skeleton a bonepile_grave raised (`raised`) climbs up out of the ground
## first, and crumbles away when it's killed (no pile).
##
## Both can be knocked off edges (they never walk off one), and a fall of more
## than a tile hurts: 1 health for every 2 tiles fallen, rounded up.

enum State { PATROL, CHASE, WIND_UP, SWING, RECOVER, KEEP_AWAY, THROW, RISE }

const TILE := 16.0

const BONE := {
	"health": [3, 4, 6], "speed": [1.0, 1.25, 1.5],
	# It paces the whole platform it's on, end to end (wall or edge).
	"patrol": 26.0, "chase": 42.0,
	"sight": 8.0 * TILE, "sight_up": 3.0 * TILE, "memory": 2.0,
	# Swings with the cat this close in front.
	"reach": 24.0, "wind_up": [0.5, 0.5, 0.25],
	"swing": 0.25, "lunge": [0.0, 2.0 * TILE, 3.0 * TILE], "recover": 0.7,
}

const CURSED := {
	"health": [3, 4, 6],
	# It paces near home (this far either way) until it sees the cat.
	"walk": 28.0, "patrol_range": 48.0, "sight": 12.0 * TILE, "sight_up": 4.0 * TILE, "memory": 3.0,
	# Backs off a cat closer than `near`, walks up to one further than `far`.
	"near": 4.0 * TILE, "far": 8.0 * TILE, "throw_range": 10.0 * TILE,
	# A throw's wind-up, a quicker one for a follow-up (another bone while
	# some are still out), and the rest once they're all back.
	"wind_up": 0.4, "follow_wind_up": 0.15, "rest": 0.6,
	"bones": [1, 2, 3], "bone_speed": [1.0, 1.25, 1.25], "homing": [0.0, 0.0, 60.0],
	# The femur turns this far past the cat (within these bounds), and takes
	# `bone_time` s (plus a little per tile) out and back.
	"past": 2.0 * TILE, "min_out": 4.0 * TILE, "max_out": 11.0 * TILE,
	"bone_time": 0.9, "bone_time_per_px": 0.005,
	# Thrown at shin height, rising this much at the far end: low enough that
	# the cat has to jump it.
	"throw_height": 10.0, "arc": 6.0,
}

## How long a raised skeleton takes to climb up out of the ground.
const RISE_TIME := 0.6
## A fall longer than this hurts: 1 health per `FALL_PER_DAMAGE` px, rounded up.
const SAFE_FALL := TILE
const FALL_PER_DAMAGE := 2.0 * TILE
## skeleton_cursed only takes notice of a cat it can see clearly: a line from
## its head to the cat's middle, not through walls or one-way platforms.
const CLEAR_SIGHT_MASK := 1 | 64
## Knocked past the point of balance (no ground under its middle), it
## topples off the edge at this speed.
const TOPPLE := 60.0

var state := State.PATROL
var is_cursed := false
## Raised by a bonepile_grave: it crumbles away when killed.
var raised := false
var _timer := 0.0
var _unseen := 99.0
var _home_x := 0.0
var _patrol_dir := 1.0
var _pause := 0.0
var _swing_box: Hitbox
var _bones: Array[BoneShot] = []
var _surface := 0.0
var _wind_up := 0.4
var _mask := 0
## Where a fall began (its feet's height on leaving the ground), or INF.
var _fall_from := INF


func setup() -> void:
	super.setup()
	is_cursed = enemy.creature_id == "skeleton_cursed"
	var r := enemy.rank
	enemy.max_health = (CURSED if is_cursed else BONE).health[r]
	enemy.health = enemy.max_health
	enemy.damage_scale = 1.0
	enemy.contact_hitbox.deactivate()  # its swing or its bones hurt, not touching it
	_home_x = enemy.global_position.x
	_patrol_dir = float(enemy.facing)
	if not is_cursed:
		speed_scale = BONE.speed[r]
		_swing_box = Hitbox.new()
		_swing_box.name = "SwingHitbox"
		_swing_box.collision_layer = 0
		_swing_box.collision_mask = 16  # the cat
		_swing_box.damage = 1
		_swing_box.knockback_force = 180.0
		_swing_box.active = false
		var shape := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = Vector2(22.0, 24.0)
		shape.shape = box
		shape.position = Vector2(0.0, -14.0)
		_swing_box.add_child(shape)
		enemy.add_child(_swing_box)
		enemy.defeated.connect(_collapse)
	enemy.tree_exiting.connect(_drop_bones)


## A bonepile_grave's: up out of the ground at its feet, then it acts.
func rise_from_ground() -> void:
	raised = true
	state = State.RISE
	_timer = RISE_TIME
	_surface = enemy.global_position.y
	clip_mode = 1
	clip_y = _surface
	enemy.hurtbox.invulnerable = true
	# (out of the physics while it's in the ground, or it'd be pushed out)
	_mask = enemy.collision_mask
	enemy.collision_mask = 0
	enemy.flying = true
	enemy.global_position.y = _surface + enemy.art_size.y


func behave(delta: float) -> void:
	_timer -= delta
	_pause -= delta
	_bones.assign(_bones.filter(func(b) -> bool: return is_instance_valid(b)))
	if state == State.RISE:
		enemy.velocity = Vector2.ZERO
		var t := clampf(1.0 - _timer / RISE_TIME, 0.0, 1.0)
		enemy.global_position.y = _surface + enemy.art_size.y * (1.0 - t)
		squash = Vector2(1.0 + 0.06 * sin(t * 40.0), 1.0)
		if _timer <= 0.0:
			enemy.global_position.y = _surface
			enemy.collision_mask = _mask
			enemy.flying = false
			clip_mode = 0
			squash = Vector2.ONE
			enemy.hurtbox.invulnerable = false
			state = State.PATROL
		return
	_track_fall()
	if enemy.dead:
		return
	var p: Dictionary = CURSED if is_cursed else BONE
	var c := cat_in_sight(p.sight, p.sight_up)
	if c:
		_unseen = 0.0
	else:
		_unseen += delta
	if is_cursed:
		_behave_cursed(delta, c)
	else:
		_behave_bone(delta, c)
	_teeter()


func animation() -> StringName:
	match state:
		State.WIND_UP, State.SWING, State.THROW:
			return &"attack"
		State.PATROL:
			return &"move" if absf(enemy.velocity.x) > 1.0 else &"idle"
		State.CHASE, State.KEEP_AWAY:
			return &"move" if absf(enemy.velocity.x) > 1.0 else &"idle"
	return &"idle"


func charge() -> float:
	if state == State.WIND_UP:
		var w: float = BONE.wind_up[enemy.rank]
		return clampf(1.0 - _timer / w, 0.0, 1.0)
	if state == State.THROW:
		return clampf(1.0 - _timer / _wind_up, 0.0, 1.0)
	return 0.0


func charge_color() -> Color:
	return Color(0.55, 1.0, 0.45) if is_cursed else Color(1.0, 0.6, 0.25)


func forget_cat() -> void:
	super.forget_cat()
	_unseen = 99.0
	if state in [State.CHASE, State.KEEP_AWAY, State.WIND_UP, State.THROW]:
		state = State.PATROL
	_end_swing()


# --- skeleton_bone ---------------------------------------------------------------------

func _behave_bone(delta: float, c: Node2D) -> void:
	var r := enemy.rank
	match state:
		State.PATROL:
			_patrol()
			if c:
				state = State.CHASE
		State.CHASE:
			var t := cat()
			if t == null or _unseen > BONE.memory:
				state = State.PATROL
				return
			var dx := t.global_position.x - enemy.global_position.x
			_face(dx)
			if absf(dx) <= BONE.reach and absf(t.global_position.y - enemy.global_position.y) < 28.0:
				enemy.velocity.x = 0.0
				state = State.WIND_UP
				_timer = BONE.wind_up[r]
				return
			_walk(signf(dx), BONE.chase * speed_scale)
		State.WIND_UP:
			enemy.velocity.x = 0.0
			squash = Vector2(0.94, 1.06)
			if _timer <= 0.0:
				squash = Vector2.ONE
				state = State.SWING
				_timer = BONE.swing
				_swing_box.position.x = float(enemy.facing) * 14.0
				_swing_box.activate()
				enemy.sprite.attack()
		State.SWING:
			# The lunge carries it forward (but not off an edge or into a wall).
			var lunge: float = BONE.lunge[r] / BONE.swing
			var dir := float(enemy.facing)
			enemy.velocity.x = dir * lunge if lunge > 0.0 and ground_ahead(dir, 10.0, 20.0) and not wall_ahead(dir, 6.0) else 0.0
			_swing_box.position.x = dir * 14.0
			if _timer <= 0.0:
				_end_swing()
				enemy.velocity.x = 0.0  # the lunge stops dead
				state = State.RECOVER
				_timer = BONE.recover
		State.RECOVER:
			enemy.velocity.x = move_toward(enemy.velocity.x, 0.0, 600.0 * delta)
			if _timer <= 0.0:
				state = State.CHASE if cat() else State.PATROL


func _end_swing() -> void:
	if _swing_box:
		_swing_box.deactivate()


## Killed: it collapses into a bonepile_bone of its rank, a former skeleton
## (unless a grave raised it: then it just crumbles away).
func _collapse() -> void:
	_end_swing()
	if raised:
		return
	var where := enemy.global_position
	var rank := enemy.rank
	var parent := enemy.get_parent()
	await enemy.sprite.died
	if is_instance_valid(parent) and parent.is_inside_tree() and not parent.is_queued_for_deletion():
		_leave_pile.call_deferred(parent, where, rank)


static func _leave_pile(parent: Node, where: Vector2, rank: Enemy.Rank) -> void:
	if not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	var pile := BestiaryEnemy.spawn(parent, "bonepile_bone", rank, where)
	pile.set_meta(&"former_skeleton", true)
	if pile.ai is BonepileAI:
		(pile.ai as BonepileAI).former_skeleton = true


# --- skeleton_cursed ---------------------------------------------------------------------

func _behave_cursed(_delta: float, c: Node2D) -> void:
	match state:
		State.PATROL:
			_patrol()
			if c and _sees_clearly(c):
				state = State.KEEP_AWAY
		State.KEEP_AWAY:
			var t := cat()
			if t == null or _unseen > CURSED.memory:
				state = State.PATROL
				return
			var dx := t.global_position.x - enemy.global_position.x
			_face(dx)
			# Keeps its distance, facing the cat: back off, close in, or stand.
			var want := 0.0
			if absf(dx) < CURSED.near:
				want = -signf(dx)
			elif absf(dx) > CURSED.far:
				want = signf(dx)
			if want != 0.0 and ground_ahead(want, 10.0, 20.0) and not wall_ahead(want, 6.0):
				enemy.velocity.x = want * CURSED.walk
			else:
				enemy.velocity.x = 0.0
			if _can_throw() and c and absf(dx) <= CURSED.throw_range:
				state = State.THROW
				_wind_up = CURSED.follow_wind_up if not _bones.is_empty() else CURSED.wind_up
				_timer = _wind_up
				enemy.velocity.x = 0.0
				enemy.sprite.attack()
		State.THROW:
			enemy.velocity.x = 0.0
			var t := cat()
			if t:
				_face(t.global_position.x - enemy.global_position.x)
			if _timer <= 0.0:
				if t:
					_throw(t)
				state = State.KEEP_AWAY
				_pause = CURSED.rest + _bones.back().time if not _bones.is_empty() else CURSED.rest


## Room for another bone. With none out, once it's rested from the last
## round. With some out (an elite or ultra), fewer than its limit, and the
## newest far enough through its flight that, thrown after the quick
## follow-up wind-up, they're evenly spaced: an elite's 2nd goes as the 1st
## turns back, an ultra's a third of a flight behind the one before.
func _can_throw() -> bool:
	var n: int = CURSED.bones[enemy.rank]
	if _bones.is_empty():
		return _pause <= 0.0
	if _bones.size() >= n:
		return false
	var newest: BoneShot = _bones[-1]
	return newest.progress() >= 1.0 / n - CURSED.follow_wind_up / newest.time


func _throw(t: Node2D) -> void:
	var r := enemy.rank
	var dx := t.global_position.x - enemy.global_position.x
	var bone := BoneShot.new()
	bone.mode = BoneShot.Mode.BOOMERANG
	bone.thrower = enemy
	bone.dir = signf(dx) if absf(dx) > 1.0 else float(enemy.facing)
	# Aimed at the cat's middle, from where it leaves its hand.
	var from := enemy.global_position + Vector2(bone.dir * 6.0, -CURSED.throw_height)
	var to := t.global_position + Vector2(0.0, -9.0) - from
	bone.aim = to.normalized() if to.length() > 1.0 else Vector2(bone.dir, 0.0)
	bone.distance = clampf(to.length() + CURSED.past, CURSED.min_out, CURSED.max_out)
	bone.time = (CURSED.bone_time + bone.distance * CURSED.bone_time_per_px) / CURSED.bone_speed[r]
	bone.arc = CURSED.arc
	bone.homing = CURSED.homing[r]
	enemy.get_parent().add_child(bone)
	bone.global_position = from
	bone.origin = from
	_bones.append(bone)


## Gone (killed, or the room's going): its bones in the air fly on to where
## it stood and drop.
func _drop_bones() -> void:
	for b in _bones:
		if is_instance_valid(b):
			b.thrower = null


## A clear line from its head to the cat's middle, both ways (rays only stop
## at a one-way platform coming down onto it).
func _sees_clearly(c: Node2D) -> bool:
	var eye := enemy.global_position + Vector2(0.0, -enemy.art_size.y * 0.75)
	var at := c.global_position + Vector2(0.0, -9.0)
	var space := get_world_2d().direct_space_state
	return space.intersect_ray(PhysicsRayQueryParameters2D.create(eye, at, CLEAR_SIGHT_MASK)).is_empty() \
			and space.intersect_ray(PhysicsRayQueryParameters2D.create(at, eye, CLEAR_SIGHT_MASK)).is_empty()


# --- Shared ---------------------------------------------------------------------

## Knocked past an edge far enough that its middle's over thin air (it never
## walks that far): it topples off, away from the ground it was on.
func _teeter() -> void:
	if enemy.flying or not enemy.is_on_floor() or absf(enemy._knockback) > 1.0:
		return
	var p := enemy.global_position
	if _ground_at(p.x):
		return
	var left := _ground_at(p.x - 8.0)
	var right := _ground_at(p.x + 8.0)
	if left != right:
		enemy.velocity.x = TOPPLE if left else -TOPPLE
		squash = Vector2(0.92, 1.06)


func _ground_at(x: float) -> bool:
	var y := enemy.global_position.y
	var ray := PhysicsRayQueryParameters2D.create(Vector2(x, y - 4.0), Vector2(x, y + 4.0), enemy.collision_mask)
	return not get_world_2d().direct_space_state.intersect_ray(ray).is_empty()


## Knocked off an edge: on landing, a fall of more than a tile costs 1 health
## per 2 tiles fallen (rounded up). Killed by it, it dies as usual (a
## skeleton_bone collapsing into its pile).
func _track_fall() -> void:
	if enemy.flying:
		_fall_from = INF
		return
	var y := enemy.global_position.y
	if not enemy.is_on_floor():
		if _fall_from == INF:
			_fall_from = y
		_fall_from = minf(_fall_from, y)  # (from the top, if it went up first)
		return
	if _fall_from == INF:
		return
	var fall := y - _fall_from
	_fall_from = INF
	if fall <= SAFE_FALL:
		return
	var damage := int(ceilf(fall / FALL_PER_DAMAGE))
	enemy.health -= damage
	enemy._flash_timer = 0.1
	enemy.health_bar.show_health(enemy.health, enemy.max_health, false)
	squash = Vector2(1.25, 0.75)
	if enemy.health <= 0:
		enemy._die()


## Pacing to and fro, stopping now and then at each end; never off an edge.
## skeleton_bone turns only at a wall or an edge (pacing its whole
## platform), skeleton_cursed also `patrol_range` from home.
func _patrol() -> void:
	if _pause > 0.0:
		enemy.velocity.x = 0.0
		return
	var x := enemy.global_position.x
	var past_range := is_cursed and ((x > _home_x + CURSED.patrol_range and _patrol_dir > 0.0) \
			or (x < _home_x - CURSED.patrol_range and _patrol_dir < 0.0))
	if past_range or not ground_ahead(_patrol_dir, 10.0, 20.0) or wall_ahead(_patrol_dir, 6.0):
		_patrol_dir = -_patrol_dir
		_pause = randf_range(0.5, 1.5)
		enemy.velocity.x = 0.0
		return
	enemy.velocity.x = _patrol_dir * BONE.patrol * (speed_scale if not is_cursed else 1.0)
	_face(_patrol_dir)


## Walks `dir`, stopping at an edge or a wall.
func _walk(dir: float, speed: float) -> void:
	if dir != 0.0 and ground_ahead(dir, 10.0, 20.0) and not wall_ahead(dir, 6.0):
		enemy.velocity.x = dir * speed
	else:
		enemy.velocity.x = 0.0


func _face(dx: float) -> void:
	if absf(dx) > 0.5:
		enemy.facing = int(signf(dx))
