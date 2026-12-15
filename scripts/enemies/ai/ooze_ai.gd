class_name OozeAI
extends EnemyAI
## Oozes creep (no hopping, unlike slimes). The two kinds (settings in
## PRESETS):
##
##   ooze_rot    the lurker. Creeps slowly along floors, up walls and across
##               ceilings, round any corner. On a ceiling, when the cat walks
##               underneath, it lets go and drops onto it, then creeps on from
##               where it lands. It leaves a trail of rot (RotTrail) that
##               fades after a few seconds (or at once when it dies) and stings
##               the cat for half a heart.
##   ooze_brine  the spitter. Creeps along the floor only and keeps about 5
##               tiles from the cat, backing off if it comes close. With the
##               cat in range it shows its bump (the attack animation) and a
##               charging aura that strengthens until it throws, then
##               spits a glob of brine in an arc (BrineGlob): a direct hit
##               costs a heart, and where it lands it leaves a slick puddle
##               (BrinePuddle) that slows the cat for a few seconds.
##
## Oozes have their own rank stats (RANKS): 2 health, or 4 for elite and
## ultra; elite moves 20% faster, ultra 40% faster and uses its abilities 40%
## faster.

enum State { CRAWL, LET_GO, FALL, CREEP, WINDUP }

const RANKS := {
	"health": [2, 4, 4],
	"speed": [1.0, 1.2, 1.4],
	"ability": [1.0, 1.0, 1.4],
	"damage": [1.0, 1.0, 1.0],
}

const PRESETS := {
	"ooze_rot": {
		"crawls": true, "speed": 18.0,
		# Dropping from a ceiling: how far below the cat can be, how close
		# sideways it must be, the shiver before letting go, and the wait after.
		"drop_reach": 176.0, "drop_aim": 10.0, "let_go": 0.25, "drop_every": 3.0,
		"trail_every": 6.0, "trail_life": 3.0, "trail_damage": 0.5,
	},
	"ooze_brine": {
		"crawls": false, "speed": 22.0,
		"sight": 176.0, "sight_height": 48.0,
		# The distance it keeps from the cat, give or take `slack`.
		"keep": 80.0, "slack": 14.0,
		"spit_every": 2.4, "windup": 1.50, "spit_range": 176.0, "spit_min": 24.0,
		"puddle_life": 3.0, "puddle_width": 28.0,
	},
}

const SOLID_ONLY := 1
## How far ahead along the surface it looks for a wall to climb.
const AHEAD := 6.0

var p: Dictionary
var state := State.CREEP
var _timer := 0.0
var _cooldown := 0.0
## Crawling: the surface it's on (normal n, pointing out of it) and the way
## it's going along it (d). `_feet` is its point on the surface.
var _n := Vector2.UP
var _d := Vector2.RIGHT
var _feet := Vector2.ZERO
var _since_trail := 0.0
var _mask := 0
var _unseen := 0.0
var _trails: Array[RotTrail] = []


func setup() -> void:
	super.setup()
	p = PRESETS.get(enemy.creature_id, PRESETS["ooze_brine"])
	use_rank_table(RANKS)
	_cooldown = 1.0
	if p.crawls:
		_mask = enemy.collision_mask
		enemy.knockback_resistance = 1.0  # It sticks to its surface.
		enemy.defeated.connect(_clear_trails)
		_attach(enemy.global_position, Vector2.UP, Vector2(float(enemy.facing), 0.0))


func behave(delta: float) -> void:
	_timer -= delta
	_cooldown -= delta
	_unseen += delta
	match state:
		State.CRAWL:
			_crawl(delta)
		State.LET_GO:
			# A shiver on the ceiling, then it drops.
			squash = Vector2(1.0 + 0.1 * sin(_timer * 60.0), 1.0)
			if _timer <= 0.0:
				_drop()
		State.FALL:
			enemy.rotation = rotate_toward(enemy.rotation, 0.0, 12.0 * delta)
			if enemy.is_on_floor():
				squash = Vector2(1.3, 0.7)
				_attach(enemy.global_position, Vector2.UP, Vector2(float(enemy.facing), 0.0))
		State.CREEP:
			_creep()
		State.WINDUP:
			enemy.velocity.x = 0.0
			if _timer <= 0.0:
				_spit()
				state = State.CREEP
	_keep_bar_upright()


## Winding up a spit, the aura builds to full just as it throws.
func charge() -> float:
	if state != State.WINDUP:
		return 0.0
	return clampf(1.0 - _timer / (p.windup / ability_rate), 0.0, 1.0)


func charge_color() -> Color:
	return Color(0.7, 1.0, 1.0)  # brine blue, bright


func animation() -> StringName:
	return &"move" if state == State.CRAWL or absf(enemy.velocity.x) > 1.0 else &"idle"


# --- Crawling (ooze_rot) ---------------------------------------------------------

func _attach(feet: Vector2, normal: Vector2, dir: Vector2) -> void:
	state = State.CRAWL
	enemy.flying = true  # it holds on; no gravity
	enemy.collision_mask = 0  # it moves itself along the surface
	enemy.velocity = Vector2.ZERO
	_feet = feet
	_n = normal
	_d = dir if dir.x != 0.0 or dir.y != 0.0 else Vector2.RIGHT
	_cooldown = maxf(_cooldown, 0.5)


func _crawl(delta: float) -> void:
	enemy.velocity = Vector2.ZERO
	var left: float = p.speed * speed_scale * delta
	while left > 0.0:
		var step := minf(left, 2.0)
		left -= step
		# Inner corner: a wall ahead. Climb it.
		if _solid(_feet + _d * AHEAD + _n * 3.0):
			_feet = _snap_to_face(_feet, _d)
			var old_n := _n
			_n = -_d
			_d = old_n
			_feet += _d * 1.0
			continue
		# Spiked pits and other hazards: it turns back rather than crawl in.
		if _hazard_near(_feet + _d * 10.0 - _n * 4.0) or _hazard_near(_feet + _d * 10.0 + _n * 8.0):
			_d = -_d
		_feet += _d * step
		_since_trail += step
		# Outer corner: nothing under it any more. Go round the edge.
		if not _solid(_feet - _n * 2.0):
			_feet = _snap_to_edge(_feet, _d)
			var old_d := _d
			_d = -_n
			_n = old_d
			_feet += _d * 1.0
		if _since_trail >= p.trail_every:
			_since_trail = 0.0
			_leave_trail()
	enemy.global_position = _feet
	var want := Vector2.UP.angle_to(_n)
	enemy.rotation = rotate_toward(enemy.rotation, want, 14.0 * delta)
	# Facing is along the surface, in its own frame.
	enemy.facing = 1 if _d.dot(Vector2.RIGHT.rotated(want)) > 0.0 else -1
	if _n.y > 0.5 and _cooldown <= 0.0 and _cat_below():
		state = State.LET_GO
		_timer = p.let_go / ability_rate


## The feet moved up to the face of the wall ahead (tiles are 16 px).
static func _snap_to_face(feet: Vector2, dir: Vector2) -> Vector2:
	if dir.x > 0.0:
		feet.x = floorf((feet.x + AHEAD + 1.0) / 16.0) * 16.0
	elif dir.x < 0.0:
		feet.x = ceilf((feet.x - AHEAD - 1.0) / 16.0) * 16.0
	elif dir.y > 0.0:
		feet.y = floorf((feet.y + AHEAD + 1.0) / 16.0) * 16.0
	else:
		feet.y = ceilf((feet.y - AHEAD - 1.0) / 16.0) * 16.0
	return feet


## The feet moved back onto the edge just passed (tiles are 16 px).
static func _snap_to_edge(feet: Vector2, dir: Vector2) -> Vector2:
	if dir.x != 0.0:
		feet.x = roundf(feet.x / 16.0) * 16.0
	else:
		feet.y = roundf(feet.y / 16.0) * 16.0
	return feet


func _hazard_near(point: Vector2) -> bool:
	for hazard in get_tree().get_nodes_in_group(&"hazards"):
		if (hazard as Node2D).global_position.distance_squared_to(point) < 100.0:
			return true
	return false


func _solid(point: Vector2) -> bool:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = point
	query.collision_mask = SOLID_ONLY
	return not get_world_2d().direct_space_state.intersect_point(query, 1).is_empty()


## On a ceiling, with the cat right below and nothing in between.
func _cat_below() -> bool:
	var c := cat()
	if c == null:
		return false
	var d := c.global_position - _feet
	if absf(d.x) > p.drop_aim or d.y <= 0.0 or d.y > p.drop_reach:
		return false
	var query := PhysicsRayQueryParameters2D.create(_feet + Vector2(0.0, 4.0), c.global_position + Vector2(0.0, -12.0), SOLID_MASK)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func _drop() -> void:
	state = State.FALL
	enemy.flying = false
	enemy.collision_mask = SOLID_ONLY  # falls through one-way platforms
	enemy.velocity = Vector2.ZERO
	# Hanging upside down from the ceiling, its feet are its top: start the
	# fall from where its body is.
	enemy.global_position = _feet + Vector2(0.0, 2.0)
	_cooldown = p.drop_every / ability_rate
	squash = Vector2(0.8, 1.25)


## When the ooze dies, its rot goes with it.
func _clear_trails() -> void:
	for trail in _trails:
		if is_instance_valid(trail):
			trail.vanish()
	_trails.clear()


func _leave_trail() -> void:
	var trail := RotTrail.new()
	trail.life = p.trail_life
	trail.heart_damage = p.trail_damage * enemy.damage_scale
	trail.position = _feet
	trail.rotation = Vector2.UP.angle_to(_n)
	enemy.get_parent().add_child(trail)
	_trails.append(trail)


# --- Keeping its distance and spitting (ooze_brine) ------------------------------

func _creep() -> void:
	if not enemy.is_on_floor():
		return
	var speed: float = p.speed * speed_scale
	var target := cat_in_sight(p.sight, p.sight_height)
	var seen := target != null
	if seen:
		_unseen = 0.0
	elif _unseen < 2.0:
		target = cat()
	if target == null:
		# Patrol: creep along, turning at walls and edges.
		var dir := float(enemy.facing)
		if wall_ahead(dir, 6.0) or not ground_ahead(dir, 10.0, 2.0):
			enemy.facing = -enemy.facing
			dir = -dir
		enemy.velocity.x = dir * speed
		return
	var dx := target.global_position.x - enemy.global_position.x
	var toward := signf(dx)
	enemy.facing = 1 if toward > 0.0 else -1
	var dist := absf(dx)
	var move := 0.0
	if dist < p.keep - p.slack:
		move = -toward  # too close: back off
	elif dist > p.keep + p.slack:
		move = toward
	if move != 0.0 and (wall_ahead(move, 6.0) or not ground_ahead(move, 10.0, 2.0)):
		move = 0.0  # cornered (or at an edge): stand and spit
	enemy.velocity.x = move * speed * (1.3 if move == -toward else 1.0)
	if seen and _cooldown <= 0.0 and dist <= p.spit_range and dist >= p.spit_min:
		state = State.WINDUP
		_timer = p.windup / ability_rate
		enemy.velocity.x = 0.0
		enemy.sprite.attack()


func _spit() -> void:
	_cooldown = p.spit_every / ability_rate
	var c := cat()
	if c == null:
		return
	var glob := BrineGlob.new()
	glob.damage = enemy.scaled_damage(1)
	glob.puddle_life = p.puddle_life
	glob.puddle_width = p.puddle_width
	var from := enemy.global_position + Vector2(float(enemy.facing) * 8.0, -10.0)
	var to := c.global_position + Vector2(0.0, -6.0)
	# An arc that lands on the cat: flight time grows with the distance.
	var t := clampf(absf(to.x - from.x) / 150.0, 0.45, 1.1)
	glob.velocity = Vector2((to.x - from.x) / t, (to.y - from.y - 0.5 * glob.fall_gravity * t * t) / t)
	glob.position = from
	enemy.get_parent().add_child(glob)


## The health bar turns with the ooze (it sits off the surface, past the
## body) but its bar stays level.
func _keep_bar_upright() -> void:
	if enemy.health_bar:
		enemy.health_bar.rotation = -enemy.rotation
