class_name JellyAI
extends EnemyAI
## Jellies wobble along the ground in small hops: a squash, a hop, a squash
## on landing, a pause. With the cat in view within 6 tiles they hop toward
## it; otherwise they hop about near home. They don't hop off edges or into
## walls.
##
## jelly_frost (the urchin): slow. Half a heart on touch. Every 5 s it
## freezes into a spiky ice shell for 2 s: frost creeps over it for 0.5 s
## first (its icy glow and frost specks), then spikes stand out all round
## it and it stops moving. While spiky, a scratch on it (side, up, or a
## pogo) still lands, but the cat takes half a heart back (no knockback; a
## pogo still bounces); specials (spin, dash, pounce) don't. Touching the
## shell costs the same. 4 health.
##
## jelly_venom (the splitter): hops a little quicker. Its touch is half a
## heart and poisons like a spider_venom's bite (half a heart twice, 1.5 s
## apart). Killed, it splits into 2 jellies half its size (2 health,
## faster), and those each split once more into 2 tiny ones (1 health,
## faster still) that don't: one jelly can become 7. 3 health. The splits
## land a moment out of reach of the blow that made them, and seldom heal
## the cat when killed (one in ten).
##
## Ranks:
## - jelly_frost: elite 6 health, spiky 3 s of every 5; ultra 8 health
##   (3 s of 5), its thorns cost a full heart, and when the shell thaws it
##   shatters into ice shards (IceShard: half a heart each).
## - jelly_venom: elite 4 health, splits into 3 each time (up to 13); ultra
##   6 health (into 3), and its tiny ones leave a poison puddle (2 s) when
##   they pop.

enum State { GROUND, AIR, SPIKY }

const TILE := 16.0

const FROST := {
	"health": [4, 6, 8], "hop_speed": 30.0, "hop_height": 8.0, "pause": 0.8,
	"cycle": 5.0, "frost": 0.5, "spiky": [2.0, 3.0, 3.0], "thorns": [0.5, 0.5, 1.0],
	"touch": 0.5, "shatter": [false, false, true], "shards": 8,
}

const VENOM := {
	"health": [3, 4, 6], "hop_speed": 40.0, "hop_height": 10.0, "pause": 0.55,
	"touch": 0.5, "poison_ticks": 2, "poison_every": 1.5, "poison_amount": 0.5,
	# By generation: big, the first splits, the tiny ones.
	"split_health": [0, 2, 1], "size": [1.0, 0.5, 0.35], "faster": [1.0, 1.4, 1.8],
	"splits": [2, 3, 3], "puddle": [false, false, true], "puddle_life": 2.0,
	"split_heal": 0.1, "split_safe": 0.4,
}

const SIGHT := 6.0 * TILE
const PATROL := 2.0 * TILE

const ICE := Color(0.78, 0.92, 1.0)
const ICE_DARK := Color(0.45, 0.68, 0.95)
const FROST_SPECK := Color(0.92, 0.97, 1.0)

var is_frost := true
var state := State.GROUND
## jelly_venom: 0 the first, 1 its splits, 2 the tiny ones.
var generation := 0
var _timer := 0.0
var _air_vx := 0.0
var _patrol_dir := 1.0
var _home := Vector2.ZERO
var _speed := 1.0
var _clock := 0.0
var _safe := 0.0
var _specks: Array[Vector2] = []


func setup() -> void:
	super.setup()
	is_frost = enemy.creature_id == "jelly_frost"
	var r := enemy.rank
	enemy.damage_scale = 1.0
	enemy.contact_hitbox.damage = 1
	_home = enemy.global_position
	_patrol_dir = 1.0 if randf() < 0.5 else -1.0
	_timer = randf() * 0.5
	_speed = speed_scale
	if is_frost:
		enemy.max_health = FROST.health[r]
		enemy.contact_hitbox.heart_damage = FROST.touch
		_clock = randf() * FROST.cycle
		enemy.hurtbox.hit_received.connect(_thorns)
		for i in 10:
			_specks.append(Vector2(randf_range(-0.45, 0.45), randf_range(-0.9, -0.1)))
	else:
		generation = int(enemy.get_meta(&"jelly_gen", 0))
		enemy.max_health = VENOM.health[r] if generation == 0 else VENOM.split_health[generation]
		enemy.contact_hitbox.heart_damage = VENOM.touch
		enemy.contact_hitbox.hit_landed.connect(_poison)
		enemy.defeated.connect(_split)
		_speed *= VENOM.faster[generation]
		if generation > 0:
			enemy.heal_chance = VENOM.split_heal
			# Out of reach of the blow that split its parent.
			_safe = VENOM.split_safe
			enemy.hurtbox.invulnerable = true
			state = State.AIR
			_air_vx = enemy.velocity.x
	enemy.health = enemy.max_health


func behave(delta: float) -> void:
	_timer -= delta
	if _safe > 0.0:
		_safe -= delta
		if _safe <= 0.0 and not enemy.dead:
			enemy.hurtbox.invulnerable = false
	if is_frost:
		_cycle(delta)
	match state:
		State.GROUND:
			enemy.velocity.x = 0.0
			if _timer <= 0.0 and enemy.is_on_floor():
				_decide()
		State.AIR:
			enemy.velocity.x = _air_vx
			if enemy.is_on_floor() and enemy.velocity.y >= 0.0:
				_land()
		State.SPIKY:
			enemy.velocity.x = 0.0
	queue_redraw()


func animation() -> StringName:
	if state == State.SPIKY:
		return &"idle"
	return &"move" if state == State.AIR else &"idle"


func charge() -> float:
	if is_frost and state != State.SPIKY:
		var start: float = FROST.cycle - FROST.spiky[enemy.rank] - FROST.frost
		if _clock > start:
			return clampf((_clock - start) / FROST.frost, 0.0, 1.0)
	return 0.0


func charge_color() -> Color:
	return Color(0.75, 0.92, 1.0) if is_frost else Color(0.45, 1.0, 0.35)


func forget_cat() -> void:
	super.forget_cat()
	_home = enemy.global_position


# --- Hopping -----------------------------------------------------------------------

func _decide() -> void:
	var c := cat_in_sight(SIGHT, 3.0 * TILE)
	var dir: float
	if c:
		dir = signf(c.global_position.x - enemy.global_position.x)
		if absf(c.global_position.x - enemy.global_position.x) < 4.0:
			_timer = 0.2  # right under it
			return
	else:
		if (enemy.global_position.x - _home.x) * _patrol_dir > PATROL:
			_patrol_dir = -_patrol_dir
		dir = _patrol_dir
	var p: Dictionary = FROST if is_frost else VENOM
	var speed: float = p.hop_speed * _speed
	var height: float = p.hop_height
	var reach := speed * air_time(height)
	enemy.facing = 1 if dir > 0.0 else -1
	if wall_ahead(dir, maxf(reach, 6.0)) or not ground_ahead(dir, reach + 4.0, 6.0):
		if c == null:
			_patrol_dir = -_patrol_dir
		_timer = p.pause * 0.5
		return
	_air_vx = dir * speed
	enemy.velocity = Vector2(_air_vx, -jump_speed(height))
	squash = Vector2(0.8, 1.25)
	state = State.AIR


func _land() -> void:
	enemy.velocity.x = 0.0
	squash = Vector2(1.3, 0.75)
	state = State.GROUND
	var p: Dictionary = FROST if is_frost else VENOM
	_timer = p.pause / _speed


# --- jelly_frost -------------------------------------------------------------------

## Its freeze cycle: thawed, frost creeping over it, then spiky.
func _cycle(delta: float) -> void:
	var r := enemy.rank
	_clock += delta
	var spiky_from: float = FROST.cycle - FROST.spiky[r]
	if _clock >= FROST.cycle:
		_clock -= FROST.cycle
		_thaw()
	elif _clock >= spiky_from and state != State.SPIKY:
		state = State.SPIKY
		enemy.contact_hitbox.heart_damage = FROST.thorns[r]
		enemy.sprite.self_modulate = Color(0.8, 0.92, 1.15)
		squash = Vector2(1.2, 0.85)


func _thaw() -> void:
	if state != State.SPIKY:
		return
	state = State.AIR if not enemy.is_on_floor() else State.GROUND
	_air_vx = 0.0
	_timer = 0.3
	enemy.contact_hitbox.heart_damage = FROST.touch
	enemy.sprite.self_modulate = Color.WHITE
	squash = Vector2(0.85, 1.15)
	if FROST.shatter[enemy.rank]:
		_shatter()


func is_spiky() -> bool:
	return state == State.SPIKY


## A scratch on the spiky shell lands, but the thorns sting the cat back.
## Specials go through unharmed.
func _thorns(hitbox: Hitbox) -> void:
	if state != State.SPIKY:
		return
	var c := cat() as Player
	if c and hitbox == c.scratch_hitbox:
		c.sting(FROST.thorns[enemy.rank], 0.4)


## Ultra, thawing: the shell bursts into shards flying out and up.
func _shatter() -> void:
	var n: int = FROST.shards
	var from := enemy.global_position + Vector2(0.0, -enemy.art_size.y / 2.0)
	for i in n:
		var a := lerpf(deg_to_rad(-170.0), deg_to_rad(-10.0), float(i) / (n - 1))
		var shard := IceShard.new()
		shard.velocity = Vector2.from_angle(a) * 150.0
		enemy.get_parent().add_child(shard)
		shard.global_position = from


# --- jelly_venom -------------------------------------------------------------------

func _poison(target: Node) -> void:
	if target is Hurtbox and target.get_parent() is Player:
		(target.get_parent() as Player).poison(VENOM.poison_ticks, VENOM.poison_every, VENOM.poison_amount)


## Killed: it splits into smaller jellies that pop out to either side (the
## tiny ones don't; an ultra's tiny ones leave a puddle).
func _split() -> void:
	var r := enemy.rank
	var at := enemy.global_position
	var parent := enemy.get_parent()
	if generation >= 2:
		if VENOM.puddle[r]:
			JellyAI._leave_puddle.call_deferred(parent, at)
		return
	var n: int = VENOM.splits[r]
	for i in n:
		var side := lerpf(-1.0, 1.0, float(i) / (n - 1))
		JellyAI._pop_out.call_deferred(parent, enemy.creature_id, at + Vector2(side * 4.0, -2.0), side, r, generation + 1)


static func _pop_out(parent: Node, id: String, at: Vector2, side: float, r: Enemy.Rank, gen: int) -> void:
	if not is_instance_valid(parent) or parent.is_queued_for_deletion():
		return
	var child := BestiaryEnemy.spawn(parent, id, r, at, VENOM.size[gen], {&"jelly_gen": gen})
	var vx := side * 70.0
	child.velocity = Vector2(vx, -170.0)
	(child.ai as JellyAI)._air_vx = vx


static func _leave_puddle(parent: Node, at: Vector2) -> void:
	if not is_instance_valid(parent) or parent.is_queued_for_deletion():
		return
	var hit := (parent as Node2D).get_world_2d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters2D.create(at + Vector2(0.0, -4.0), at + Vector2(0.0, 48.0), SOLID_MASK | 64))
	var puddle := VenomPuddle.new()
	puddle.life = VENOM.puddle_life
	parent.add_child(puddle)
	puddle.global_position = hit.position if not hit.is_empty() else at


# --- Drawing -----------------------------------------------------------------------

func _draw() -> void:
	if not is_frost or enemy.dead:
		return
	var w := enemy.art_size.x
	var h := enemy.art_size.y
	var mid := Vector2(0.0, -h * 0.55)
	var frost := charge()
	if frost > 0.0 and state != State.SPIKY:
		# Frost creeping over it, speck by speck.
		var shown := int(ceilf(frost * _specks.size()))
		for i in shown:
			var s := _specks[i]
			draw_rect(Rect2(Vector2(s.x * w, s.y * h).round(), Vector2(2, 1)), FROST_SPECK)
	if state != State.SPIKY:
		return
	# The ice shell's spikes, all round it.
	var grow := clampf((_clock - (FROST.cycle - FROST.spiky[enemy.rank])) / 0.1, 0.3, 1.0)
	var rx := w * 0.5
	var ry := h * 0.5
	for i in 12:
		var a := TAU * i / 12.0 + 0.2
		var dir := Vector2(cos(a), sin(a))
		var base := mid + Vector2(dir.x * rx, dir.y * ry)
		if base.y > -1.0:
			continue  # none into the ground
		var side := Vector2(-dir.y, dir.x) * 2.5
		var tip := base + dir * 6.0 * grow
		draw_colored_polygon(PackedVector2Array([base + side, tip, base - side]), ICE)
		draw_line(base, tip, ICE_DARK, 1.0)
		draw_rect(Rect2(tip.round() - Vector2(0.5, 0.5), Vector2(1, 1)), FROST_SPECK)
