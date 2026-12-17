class_name BonepileAI
extends EnemyAI
## Bonepiles sit where they are, harmless to touch.
##
## bonepile_bone: looks like an ordinary heap until the cat is within a few
## tiles (and in view); then its skull rises and it lobs bones at the cat in
## arcs every couple of seconds (half a heart each), sinking back down when
## the cat's gone. 2 health. A pile a skeleton_bone collapsed into is
## flagged `former_skeleton` (for mechanics to come).
##
## bonepile_grave: while the cat's near, every few seconds it rattles and
## raises a skeleton_bone from the ground beside it, up to a cap; at the cap
## it throws a bone at the cat instead. Skeletons it raised crumble away when
## killed. Breaking it stops them coming. 10 health.
##
## Ranks:
## - bonepile_bone: elite 4 health, lobs 2 bones in a spread every 1.5 s;
##   ultra 6 health, 3 bones every 1 s.
## - bonepile_grave: elite cap 3, now and then (25%) raising a
##   skeleton_cursed instead; ultra cap 6, half its raisings skeleton_cursed,
##   raising faster the fewer it has out (every 1 s with none, slowing to 3 s
##   for the 6th; bones at its cap every 3 s).

enum State { DORMANT, RISING, RISEN, RATTLE }

const TILE := 16.0
const SIGHT_MASK := 1 | 2

const PILE := {
	"health": [2, 4, 6],
	# Wakes with the cat this close (in view), sleeps again past `sleep` or
	# with it out of view this long.
	"wake": 5.0 * TILE, "wake_up": 4.0 * TILE, "sleep": 7.0 * TILE, "memory": 2.0,
	"rise": 0.4, "first": 0.6,
	"every": [2.0, 1.5, 1.0], "volley": [1, 2, 3],
	# Bones land this far apart round the cat in a volley, after this long.
	"spread": 20.0, "flight": 0.8,
}

const GRAVE := {
	"health": [10, 15, 20],
	"near": 10.0 * TILE,
	"every": 4.0, "rattle": 0.6,
	# The ultra raises faster the fewer it has out: every `ramp[0]` s with
	# none, slowing evenly to `ramp[1]` s for its last (its cap'th), and its
	# bones at the cap come every `ramp[1]` s too. Others keep to `every`.
	"ramp": [[], [], [1.0, 3.0]],
	"cap": [2, 3, 6], "cursed": [0.0, 0.25, 0.5],
	# Raises skeletons this far to either side of it, by turns.
	"beside": 22.0, "flight": 0.9,
}

var state := State.DORMANT
var is_grave := false
## A pile a skeleton_bone collapsed into.
var former_skeleton := false
var _timer := 0.0
var _unseen := 99.0
var _side := 1.0
var _raised: Array[BestiaryEnemy] = []
var _shake := 0.0


func setup() -> void:
	super.setup()
	is_grave = enemy.creature_id == "bonepile_grave"
	var r := enemy.rank
	enemy.max_health = (GRAVE if is_grave else PILE).health[r]
	enemy.health = enemy.max_health
	enemy.damage_scale = 1.0
	enemy.knockback_resistance = 1.0
	enemy.contact_hitbox.deactivate()
	former_skeleton = enemy.get_meta(&"former_skeleton", false)
	_timer = (_interval() if not GRAVE.ramp[r].is_empty() else GRAVE.every * 0.5) - GRAVE.rattle if is_grave else 0.0


func behave(delta: float) -> void:
	_timer -= delta
	enemy.velocity.x = 0.0
	_raised.assign(_raised.filter(func(e) -> bool: return is_instance_valid(e) and not e.dead))
	if is_grave:
		_behave_grave(delta)
	else:
		_behave_pile(delta)


func animation() -> StringName:
	match state:
		State.RISING, State.RISEN:
			return &"move"
		State.RATTLE:
			return &"attack"
	return &"idle"


func charge() -> float:
	if state == State.RATTLE:
		return clampf(1.0 - _timer / GRAVE.rattle, 0.0, 1.0)
	return 0.0


func charge_color() -> Color:
	return Color(0.7, 0.4, 1.0)


func forget_cat() -> void:
	super.forget_cat()
	_unseen = 99.0
	if not is_grave and state != State.DORMANT:
		_sink()
	elif is_grave:
		state = State.DORMANT


# --- bonepile_bone ---------------------------------------------------------------------

func _behave_pile(delta: float) -> void:
	var c := cat()
	var d := INF if c == null else absf(c.global_position.x - enemy.global_position.x)
	if c and _sees(c):
		_unseen = 0.0
	else:
		_unseen += delta
	match state:
		State.DORMANT:
			if c and d <= PILE.wake and enemy.global_position.y - c.global_position.y <= PILE.wake_up \
					and c.global_position.y - enemy.global_position.y < TILE * 2.0 and _unseen == 0.0:
				state = State.RISING
				_timer = PILE.rise
				enemy.sprite.attack()
				squash = Vector2(0.9, 1.15)
		State.RISING:
			squash = squash.lerp(Vector2.ONE, 0.2)
			if _timer <= 0.0:
				state = State.RISEN
				_timer = PILE.first
		State.RISEN:
			if c == null or d > PILE.sleep or _unseen > PILE.memory:
				_sink()
				return
			enemy.facing = int(signf(c.global_position.x - enemy.global_position.x)) if absf(c.global_position.x - enemy.global_position.x) > 1.0 else enemy.facing
			if _timer <= 0.0:
				_timer = PILE.every[enemy.rank]
				_volley(c)


## Lobs its bones at the cat: one at it, the rest spread round it.
func _volley(c: Node2D) -> void:
	var n: int = PILE.volley[enemy.rank]
	enemy.sprite.attack()
	squash = Vector2(1.15, 0.88)
	for i in n:
		var off := (float(i) - float(n - 1) / 2.0) * PILE.spread
		_lob(c.global_position + Vector2(off, 0.0), PILE.flight)


func _sink() -> void:
	state = State.DORMANT
	squash = Vector2(1.1, 0.9)


# --- bonepile_grave ---------------------------------------------------------------------

func _behave_grave(delta: float) -> void:
	var c := cat()
	var near := c != null and c.global_position.distance_to(enemy.global_position) <= GRAVE.near
	match state:
		State.DORMANT:
			squash = squash.lerp(Vector2.ONE, 0.2)
			if near and _timer <= 0.0:
				state = State.RATTLE
				_timer = GRAVE.rattle
				enemy.sprite.attack()
		State.RATTLE:
			_shake += delta * 60.0
			squash = Vector2(1.0 + 0.05 * sin(_shake), 1.0 - 0.04 * sin(_shake * 1.3))
			if _timer <= 0.0:
				squash = Vector2.ONE
				state = State.DORMANT
				if c != null:
					if _raised.size() < GRAVE.cap[enemy.rank]:
						_raise()
					else:
						_lob(c.global_position, GRAVE.flight)  # at its cap: a bone instead
				_timer = _interval() - GRAVE.rattle  # (the rattle's part of the wait)


## How long until it next raises a skeleton (or throws a bone, at its cap),
## counting its rattle: the ultra's quicker the fewer it has out.
func _interval() -> float:
	var ramp: Array = GRAVE.ramp[enemy.rank]
	if ramp.is_empty():
		return GRAVE.every
	var cap: int = GRAVE.cap[enemy.rank]
	var t := clampf(float(_raised.size()) / float(maxi(cap - 1, 1)), 0.0, 1.0)
	return lerpf(ramp[0], ramp[1], t)


## Up comes a skeleton (now and then a skeleton_cursed, for an elite or
## ultra) out of the ground beside it.
func _raise() -> void:
	var id := "skeleton_cursed" if randf() < GRAVE.cursed[enemy.rank] else "skeleton_bone"
	var where := enemy.global_position + Vector2(_side * GRAVE.beside, 0.0)
	# Not into a wall or over a drop: the other side, or right on top of it.
	if not _standable(where):
		where = enemy.global_position + Vector2(-_side * GRAVE.beside, 0.0)
		if not _standable(where):
			where = enemy.global_position
	_side = -_side
	var skeleton := BestiaryEnemy.spawn(enemy.get_parent(), id, Enemy.Rank.NORMAL, where)
	if skeleton.ai is SkeletonAI:
		(skeleton.ai as SkeletonAI).rise_from_ground()
	_raised.append(skeleton)


## Ground under `at` and no wall there.
func _standable(at: Vector2) -> bool:
	var space := get_world_2d().direct_space_state
	var down := PhysicsRayQueryParameters2D.create(at + Vector2(0.0, -4.0), at + Vector2(0.0, 4.0), 1 | 64)
	if space.intersect_ray(down).is_empty():
		return false
	var across := PhysicsRayQueryParameters2D.create(enemy.global_position + Vector2(0.0, -8.0), at + Vector2(0.0, -8.0), 1)
	return space.intersect_ray(across).is_empty()


# --- Shared ---------------------------------------------------------------------

## A bone lobbed from its skull to land at `to` in `flight` s.
func _lob(to: Vector2, flight: float) -> void:
	var bone := BoneShot.new()
	var from := enemy.global_position + Vector2(0.0, -enemy.art_size.y * 0.7)
	bone.velocity = BoneShot.lob_velocity(from, to + Vector2(0.0, -6.0), flight, bone.fall_gravity)
	enemy.get_parent().add_child(bone)
	bone.global_position = from


func _sees(c: Node2D) -> bool:
	var ray := PhysicsRayQueryParameters2D.create(enemy.global_position + Vector2(0.0, -10.0), c.global_position + Vector2(0.0, -12.0), SIGHT_MASK)
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()
